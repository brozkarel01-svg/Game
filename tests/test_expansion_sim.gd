extends SceneTree
const Sim = preload("res://scripts/colony.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func fixture(count: int = 1):
	var c = Sim.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Sim.FOUNDING_DURATION
	c.workers = count
	c.sync_agents()
	return c

func room(c, kind: String, slot: int) -> void:
	check(c.plan_room(kind, slot), "Could not plan %s at %d" % [kind, slot])
	c.rooms[-1].progress = 1.0

func write_save(data: Dictionary, path: String = "user://expanded.json") -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()

func roundtrip(c, label: String) -> void:
	check(c.save_game("user://expanded.json") == OK, "Save failed: " + label)
	var loaded = Sim.new()
	check(loaded.load_game("user://expanded.json"), "Load failed: " + label)
	check(loaded.snapshot() == c.snapshot(), "Round trip changed state: " + label)

func total_protein(c) -> float:
	var amount: float = c.carcass_remaining + c.raw_protein + c.protein_food
	for body in c.pending_carcasses:
		amount += float(body.amount)
	for agent in c.agents:
		amount += float(agent.processing_amount)
		if agent.cargo_kind == "protein":
			amount += float(agent.cargo)
	return amount

func hierarchy_and_eta() -> void:
	var c = fixture()
	check(Sim.ROOM_TYPES.size() == 10 and Sim.BASE_TEMPO == 0.25, "Expanded kinds or slow base tempo missing")
	check(not c.plan_room("PROCESSING_ROOM", 3), "Deep room had no completed parent")
	check(c.plan_room("PANTRY_ROOM", 0), "First room blocked")
	check(not c.plan_room("PROCESSING_ROOM", 3), "Unfinished parent allowed branch")
	c.rooms[0].progress = 1.0
	room(c, "PROCESSING_ROOM", 3)
	check(not c.request_removal(0), "Removing parent disconnected existing child")
	room(c, "REFUSE_ROOM", 6)
	room(c, "NURSERY_ROOM", 1)
	room(c, "VENTILATION_ROOM", 4)
	room(c, "PANTRY_ROOM", 7)
	room(c, "LIVING_ROOM", 2)
	room(c, "PANTRY_ROOM", 5)
	room(c, "PANTRY_ROOM", 8)
	check(c.rooms.size() == 9 and not c.plan_room("PANTRY_ROOM", MapLayout.SLOT_COUNT), "Existing nine-room fixture or expanded map boundary failed")
	check(c.processing_slot() == 3 and c.refuse_slot() == 6, "Functional room lookup failed")
	check(c.forage_route(8).has(MapLayout.room_center(5)), "Deep transport skipped ancestor room")
	roundtrip(c, "nine connected rooms")
	var full = fixture()
	for slot in 9:
		room(full, "PANTRY_ROOM", slot)
	full.food = full.food_capacity()
	check(full.food == 760, "Expanded pantry capacity incorrect")
	roundtrip(full, "nine full pantries")
	var item := {"id": 1, "stage": 1, "age": 4.0}
	check(is_equal_approx(c.brood_eta(item), 8.0 / 1.2), "Larva pupation ETA incorrect")
	check(is_equal_approx(c.brood_eta(item, true), 18.0 / 1.2), "Larva adult ETA incorrect")
	c.food = 0
	check(c.brood_eta(item, true) > 18, "Hunger not reflected in ETA")
	var ids = Sim.new()
	ids.advance(Sim.FOUNDING_DURATION + 20)
	check(ids.next_brood_id > 2, "New brood did not acquire stable IDs")
	var seen: Array = []
	for egg in ids.brood:
		check(egg.id not in seen, "Duplicate brood ID")
		seen.append(egg.id)
	roundtrip(ids, "stable brood IDs")

func carcass_pipeline() -> void:
	var defenders = fixture(6)
	defenders.gather_priority = false
	check(defenders.dispatch_expedition() and defenders.reinforce_expedition(), "Could not prepare combat")
	for agent in defenders.agents:
		agent.phase = "combat"
		agent.travel = 1.0
	defenders.elapsed = 135
	defenders.advance(4)
	check(defenders.defeated_predators == 1 and defenders.carcass_remaining == 18, "Victory did not create one finite corpse")
	var position: Vector2 = defenders.carcass_position
	defenders.advance(2)
	defenders._create_carcass(0, position)
	check(total_protein(defenders) == 18, "One victory generated duplicate protein")
	defenders._create_carcass(1, Vector2(330, 249))
	check(defenders.carcass_position == position and total_protein(defenders) == 36 and defenders.pending_carcasses.size() == 1, "Later corpse moved old body or lost finite material")
	defenders.elapsed = 240
	roundtrip(defenders, "active and queued finite carcasses")
	var c = fixture()
	c.elapsed = 140
	c._create_carcass(0, Vector2(377, 249))
	# A real victory leaves this visit's predator dead. Keep that state when
	# advancing only worker ticks (which deliberately do not advance time).
	c.enemy_cycle = 0
	c.enemy_health = 0
	c.tick_workers()
	check(c.agents[0].cargo_kind == "plant", "Corpse harvested without processing room")
	c.agents[0].phase = "idle"
	room(c, "PROCESSING_ROOM", 0)
	c.workers = 2
	c.sync_agents()
	c.food = 10
	var hauled := false
	var deposited := false
	var processed := false
	for i in 6000:
		c.tick_workers()
		var agent: Dictionary = c.agents[0]
		hauled = hauled or (not c.carcass_haul.is_empty() and c.carcass_haul.phase == "moving")
		deposited = deposited or c.raw_protein > 0
		processed = processed or agent.phase == "processing"
		check(is_equal_approx(total_protein(c), 18), "Finite protein duplicated/lost during hauling or processing")
		if i % 200 == 0:
			roundtrip(c, "in-flight protein stage")
		if c.protein_food >= 18:
			break
	check(hauled and deposited and processed, "Missing hauling, raw deposit or autonomous processing phase")
	check(c.carcass_remaining == 0 and c.raw_protein == 0 and c.protein_food == 18 and c.food == 28, "Corpse did not become separate protein stock")
	check(is_equal_approx(c.waste, 3.6), "Processing waste missing")
	roundtrip(c, "finished processor resting in processing room")
	# Full capacity suspends conversion while preserving the worker's reserved batch.
	c.food = c.food_capacity()
	c.raw_protein = 2
	c.agents[0].phase = "idle"
	c.tick_workers()
	check(c.raw_protein == 2, "Full food store consumed raw protein")
	c.food -= 2
	c.tick_workers()
	check(c.agents[0].phase == "processing" and c.raw_protein == 0, "Processing did not reserve raw batch")
	check(c.request_removal(0), "Could not remove processor")
	check(c.raw_protein == 2 and c.agents[0].processing_amount == 0, "Removing processor lost or duplicated reserved raw protein")
	roundtrip(c, "processor removal preserved raw protein")

func conditions_and_save() -> void:
	var bare = fixture()
	var ventilated = fixture()
	room(ventilated, "VENTILATION_ROOM", 0)
	bare.elapsed = 195
	ventilated.elapsed = 195
	for i in 100:
		bare.tick_conditions()
		ventilated.tick_conditions()
	check(ventilated.humidity < bare.humidity and ventilated.condition_speed() > bare.condition_speed(), "Ventilation did not regulate wet climate/work")
	var clean = fixture()
	clean.gather_priority = false
	clean.waste = 4
	var dirty_development: float = clean.development_factor()
	room(clean, "REFUSE_ROOM", 0)
	clean.tick_workers()
	check(clean.agents[0].phase == "cleaning" and clean.agents[0].task_delay > 0 and clean.waste == 4, "Refuse cleanup skipped physical worker arrival")
	for i in 200:
		if clean.waste < 4:
			break
		clean.tick_workers()
		if clean.agents[0].task_delay > 0:
			check(clean.waste == 4, "Waste disappeared while the cleaner was still travelling")
	check(clean.waste == 3 and clean.agents[0].phase == "idle", "Arrived refuse worker did not complete exactly one cleanup")
	check(clean.development_factor() > dirty_development, "Waste cleanup did not restore brood conditions")
	roundtrip(clean, "finished cleaner resting in refuse room")
	# Egg production consumes each food class proportionally too.
	var laying = fixture()
	laying.gather_priority = false
	laying.food = 10
	laying.protein_food = 10
	laying.lay_clock = 9
	laying.advance(Sim.STEP)
	check(laying.protein_food == laying.food and laying.brood.size() == 1, "Egg laying left more protein food than total stock")
	roundtrip(laying, "protein-funded egg laying")
	var old: Dictionary = laying.snapshot()
	old.version = 7
	for key in ["next_brood_id", "carcass_remaining", "carcass_x", "carcass_y", "carcass_cycle", "pending_carcasses", "raw_protein", "protein_food", "waste"]:
		old.erase(key)
	for agent in old.agents:
		for key in ["cargo_kind", "carcass_x", "carcass_y", "processing_amount"]:
			agent.erase(key)
	for item in old.brood:
		item.erase("id")
	write_save(old)
	var migrated = Sim.new()
	check(migrated.load_game("user://expanded.json") and migrated.brood[0].id == 1 and migrated.next_brood_id == 2, "Legacy v7 brood IDs did not migrate")
	check(migrated.raw_protein == 0 and migrated.protein_food == 0 and migrated.waste == 0, "Legacy v7 fabricated new resources")
	var before: Dictionary = migrated.snapshot()
	var malformed_agent := old.duplicate(true)
	malformed_agent.agents = [null]
	write_save(malformed_agent)
	check(not migrated.load_game("user://expanded.json") and migrated.snapshot() == before, "Malformed legacy worker bypassed migration guard")
	for broken in [null, {}, "invalid", [null]]:
		var corrupt := old.duplicate(true)
		corrupt.brood = broken
		write_save(corrupt)
		check(not migrated.load_game("user://expanded.json") and migrated.snapshot() == before, "Malformed legacy brood mutated loaded state")
	var no_parent := before.duplicate(true)
	no_parent.rooms = [{"kind": "NURSERY_ROOM", "slot": 3, "progress": 1.0}]
	write_save(no_parent)
	check(not migrated.load_game("user://expanded.json"), "Disconnected saved room accepted")
	var reused_id := before.duplicate(true)
	reused_id.brood.append(reused_id.brood[0].duplicate(true))
	write_save(reused_id)
	check(not migrated.load_game("user://expanded.json"), "Duplicate brood ID accepted")
	for key in ["raw_protein", "protein_food", "waste", "carcass_remaining", "next_brood_id"]:
		var corrupt := before.duplicate(true)
		corrupt[key] = -1
		write_save(corrupt)
		check(not migrated.load_game("user://expanded.json") and migrated.snapshot() == before, "Malformed v8 resource accepted: " + key)

func _initialize() -> void:
	hierarchy_and_eta()
	carcass_pipeline()
	conditions_and_save()
	if failures == 0:
		print("PASS: connected nine-room map, brood IDs/ETA, finite carcass transport and processing conservation, waste/climate functions, v8 save and v7 migration")
	quit(0 if failures == 0 else 1)
