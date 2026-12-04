extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func same_state(a: Variant, b: Variant) -> bool:
	if a is float and b is float:
		return absf(a - b) < 0.0000000001
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not same_state(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for index in a.size():
			if not same_state(a[index], b[index]):
				return false
		return true
	return a == b

func fixture(count: int = 8) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = count
	c.food = 30.0
	c.sync_agents()
	return c

func complete(c: Colony, kind: String, slot: int) -> void:
	check(c.plan_room(kind, slot), "Could not plan " + kind)
	if not c.rooms.is_empty():
		c.rooms[-1].progress = 1.0

func disable(c: Colony) -> void:
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)

func write_save(data: Dictionary) -> void:
	var file := FileAccess.open("user://castes.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()

func restore(c: Colony, label: String) -> Colony:
	check(c.save_game("user://castes.json") == OK, "Could not save " + label)
	var loaded := Colony.new()
	check(loaded.load_game("user://castes.json"), "Could not load " + label)
	check(same_state(loaded.snapshot(), c.snapshot()), "Round trip changed " + label)
	return loaded

func unlock_cost_and_births() -> void:
	var c := fixture(2)
	disable(c)
	check(c.can_raise_caste("worker") and not c.can_raise_caste("nurse") and not c.can_raise_caste("soldier"), "Specialists unlocked before the rearing room")
	check(not c.set_brood_caste("soldier") and not c.set_brood_caste("unknown"), "Locked or unknown caste was selectable")
	check(c.plan_room("REARING_ROOM", 0), "Rearing room plan missing")
	check(not c.can_raise_caste("nurse"), "Unfinished hall unlocked specialists")
	c.rooms[0].progress = 1.0
	check(c.set_brood_caste("soldier"), "Completed hall did not unlock soldier brood")
	c.protein_food = 10.0
	c.lay_clock = 9.0
	var old_food := c.food
	var old_protein := c.protein_food
	c.tick()
	var consumed := Colony.STEP * (0.018 + 2 * 0.004) + 4.0
	check(is_equal_approx(old_food - c.food, consumed), "Soldier egg did not consume its real food cost")
	check(is_equal_approx(c.protein_food, old_protein * (c.food / old_food)), "Caste cost created or discarded protein outside food consumption")
	check(c.brood.size() == 1 and c.brood[0].caste == "soldier" and c.workers == 2, "Selecting brood created free adults or lost caste")
	check(is_equal_approx(c.brood_eta({"caste": "soldier", "stage": 1, "age": 5.0}, true), 24.0), "Soldier development ETA uses worker stages")
	check(is_equal_approx(c.brood_eta({"caste": "nurse", "stage": 2, "age": 1.0}), 10.0), "Nurse development ETA incorrect")
	c = restore(c, "specialist egg in rearing hall")
	check(c.request_removal(0), "Could not remove specialist hall")
	check(c.selected_brood_caste == "worker" and not c.can_raise_caste("soldier") and c.brood[0].caste == "soldier", "Hall removal did not preserve existing brood and lock future specialists")
	c.brood[0].stage = 2
	c.brood[0].age = 13.9
	c.lay_clock = 0.0
	var next_id := c.next_agent_id
	c.tick()
	check(c.workers == 3 and c.agents.size() == 3 and c.agents[-1].id == next_id and c.agents[-1].caste == "soldier", "Pupa did not bind its caste to one stable new adult")
	c.sync_agents()
	check(c.agents.size() == 3 and c.caste_counts() == {"worker": 2, "nurse": 0, "soldier": 1, "digger": 0, "carrier": 0, "miner": 0}, "Sync duplicated or converted specialist birth")
	restore(c, "specialist after hall removal")
	var poor := fixture(0)
	disable(poor)
	complete(poor, "REARING_ROOM", 0)
	poor.set_brood_caste("soldier")
	poor.food = 3.0
	poor.lay_clock = 10.0
	poor.tick()
	check(poor.brood.is_empty() and poor.food > 2.0, "Insufficient reserves created an unpaid specialist egg")

func care_preferences_and_flexibility() -> void:
	var c := fixture(8)
	complete(c, "REARING_ROOM", 0)
	disable(c)
	c.agents[6].caste = "nurse"
	c.agents[7].caste = "soldier"
	c.brood = [{"id": 1, "caste": "worker", "stage": 1, "age": 0.0}]
	c.next_brood_id = 2
	c.set_work_priority("nursing", 1)
	c.set_work_priority("guarding", 1)
	c.tick_workers()
	check(c.agents[6].phase == "nursing" and c.agents[7].phase == "guarding", "Matching idle specialists did not receive care and guard assignments")
	check(c.agents[6].slot == 0 and c.brood_care_bonus() == 0, "Rearing hall did not house brood or gave care before arrival")
	for i in 160:
		c.tick_workers()
		if c.active_nurses() > 0:
			break
	check(is_equal_approx(c.brood_care_bonus(), 0.075), "Arrived nurse did not provide 1.5 times worker care")
	c.agents[6].caste = "worker"
	check(is_equal_approx(c.brood_care_bonus(), 0.05), "Ordinary caretaker's existing care bonus changed")
	c.agents[6].caste = "nurse"
	var loaded := restore(c, "care in rearing room")
	check(is_equal_approx(loaded.brood_care_bonus(), 0.075), "Save lost real nurse care")
	check(c.request_removal(0) and c.agents[6].phase == "idle" and c.brood_care_bonus() == 0, "Removed brood room retained phantom care")
	# Specialization is a preference. A colony composed solely of specialists
	# can still supply itself, dig and transport real food.
	var flexible := fixture(6)
	for agent in flexible.agents:
		agent.caste = "soldier"
	disable(flexible)
	flexible.set_work_priority("foraging", 2)
	flexible.food = 5
	var before := flexible.food
	for i in 420:
		flexible.tick_workers()
	check(flexible.delivered > 0 and flexible.food > before, "All-specialist colony could not forage")
	flexible.set_work_priority("foraging", 0)
	for i in 420:
		flexible.tick_workers()
	check(flexible.plan_room("PANTRY_ROOM", 0), "Could not queue specialist excavation")
	flexible.set_work_priority("digging", 2)
	for i in 420:
		flexible.tick()
		if flexible.completed("PANTRY_ROOM") == 1:
			break
	check(flexible.completed("PANTRY_ROOM") == 1, "Soldiers could not perform ordinary excavation")

func established_care_handoff() -> void:
	var c := fixture(6)
	complete(c, "NURSERY_ROOM", 0)
	disable(c)
	c.set_work_priority("nursing", 1)
	c.brood = [{"id": 1, "caste": "worker", "stage": 1, "age": 0.0}]
	c.next_brood_id = 2
	for i in 160:
		c.tick_workers()
		if c.active_nurses() > 0:
			break
	check(c.agents[0].phase == "nursing" and c.active_nurses() == 1, "Established ordinary care fixture did not arrive")
	# The newly specialized adult has a real loaded trip to finish. It must not
	# drop cargo or jump straight to the nursery when the preferred job is full.
	var late: Dictionary = c.agents[-1]
	late.caste = "nurse"
	late.phase = "return"
	late.cargo = 2.0
	late.travel = 0.2
	var delivered_before := c.delivered
	c.tick_workers()
	check(late.phase == "return" and late.cargo == 2.0, "Care preference interrupted a loaded returning nurse")
	var handed_off := false
	for i in 240:
		c.tick_workers()
		if late.phase == "nursing" and float(late.task_delay) <= 0:
			handed_off = true
			break
	check(handed_off and c.delivered == delivered_before + 2.0 and late.cargo == 0 and is_equal_approx(c.brood_care_bonus(), 0.075), "Late nurse did not finish delivery and replace ordinary care at a service boundary")
	# A late soldier also replaces an established ordinary guard, while care
	# continues and total adults remain constant.
	c.set_work_priority("guarding", 1)
	for i in 160:
		c.tick_workers()
	var soldier: Dictionary = c.agents[-2]
	soldier.caste = "soldier"
	soldier.phase = "idle"
	for i in 160:
		c.tick_workers()
		if soldier.phase == "guarding":
			break
	check(soldier.phase == "guarding" and c.workers == 6 and c.agents.size() == 6, "Late soldier never took over ordinary entrance guarding")

func guard_and_combat() -> void:
	var c := fixture(8)
	disable(c)
	c.set_work_priority("guarding", 2)
	c.tick_workers()
	check(c.role_counts().guarding == 2, "Default local guard capacity changed")
	check(c.plan_room("GUARD_ROOM", 0), "Guard post missing")
	c.tick_workers()
	check(c.role_counts().guarding == 2 and c.guard_combat_bonus() == 1, "Unfinished guard post provided benefits")
	c.rooms[0].progress = 1.0
	c.tick_workers()
	check(c.role_counts().guarding == 3 and is_equal_approx(c.guard_combat_bonus(), 1.1), "Completed guard post did not extend guard coverage")
	check(c.expedition_size == 0, "Local guard room auto-dispatched a lethal expedition")
	check(c.request_removal(0) and c.guard_combat_bonus() == 1.0, "Removing guard post retained combat bonus")
	for i in 160:
		c.tick_workers()
	check(c.role_counts().guarding == 2, "Removed post left excess guards allocated permanently")
	var recruitment := fixture(8)
	disable(recruitment)
	recruitment.agents[5].caste = "soldier"
	recruitment.agents[6].caste = "soldier"
	recruitment.agents[7].caste = "soldier"
	recruitment.agents[7].phase = "return"
	recruitment.agents[7].cargo = 2.0
	check(recruitment.dispatch_expedition(), "Could not dispatch mixed expedition")
	check(recruitment.agents[5].expedition and recruitment.agents[6].expedition and not recruitment.agents[7].expedition and recruitment.agents[7].cargo == 2.0, "Recruitment ignored free soldiers or interrupted a loaded carrier")
	# Godot's custom sort is not stable for ties. Both dispatch policies must
	# explicitly preserve stable identity ordering even in a large colony.
	var ordinary := fixture(50)
	disable(ordinary)
	ordinary.agents.reverse()
	check(ordinary.dispatch_expedition(), "Could not dispatch ordinary large colony")
	var ordinary_ids: Array = []
	for agent in ordinary.agents:
		if agent.expedition:
			ordinary_ids.append(agent.id)
	ordinary_ids.sort()
	check(ordinary_ids == [1, 2, 3], "Ordinary recruitment did not choose the three lowest stable IDs")
	var soldiers := fixture(50)
	disable(soldiers)
	for index in [6, 18, 30, 48]:
		soldiers.agents[index].caste = "soldier"
	soldiers.agents.reverse()
	check(soldiers.dispatch_expedition(), "Could not dispatch large specialist colony")
	var soldier_ids: Array = []
	for agent in soldiers.agents:
		if agent.expedition:
			soldier_ids.append(agent.id)
	soldier_ids.sort()
	check(soldier_ids == [7, 19, 31], "Soldier preference did not resolve caste ties by stable IDs")
	var worker_damage := battle_damage("worker", false)
	var soldier_damage := battle_damage("soldier", false)
	var post_damage := battle_damage("soldier", true)
	check(is_equal_approx(soldier_damage, worker_damage * 2.0), "Soldier did not deal double real combat damage")
	check(is_equal_approx(post_damage, soldier_damage * 1.1), "Guard post did not improve actual nearby expedition damage")

func battle_damage(caste: String, guard_post: bool) -> float:
	var c := fixture(1)
	disable(c)
	if guard_post:
		complete(c, "GUARD_ROOM", 0)
	c.agents[0].caste = caste
	c.agents[0].phase = "combat"
	c.agents[0].expedition = true
	c.agents[0].travel = 1.0
	c.elapsed = Colony.DANGER_START + Colony.DANGER_WARNING + 5.0
	c.enemy_cycle = c.danger_cycle()
	c.enemy_health = Colony.ENEMY_MAX_HEALTH
	c.tick_danger()
	return Colony.ENEMY_MAX_HEALTH - c.enemy_health

func saves_migration_and_validation() -> void:
	var c := fixture(3)
	for slot in MapLayout.SLOT_COUNT:
		complete(c, "PANTRY_ROOM", slot)
	c.agents[1].caste = "nurse"
	c.agents[2].caste = "soldier"
	c.brood = [{"id": 1, "caste": "nurse", "stage": 1, "age": 3.0}, {"id": 2, "caste": "soldier", "stage": 2, "age": 5.0}]
	c.next_brood_id = 3
	check(c.plan_connection(9, 10), "Could not prepare expanded-map connection")
	c.agents[0].phase = "digging"
	c.agents[0].slot = 9
	c.agents[0].work_job = c.work_key()
	c.agents[0].work_delay = 7.0
	check(c.agents[0].work_job > 200, "Expanded work-key fixture did not exceed the previous bound")
	restore(c, "deep connection job and mixed developing castes")
	var target := fixture(1)
	var before := target.snapshot()
	var invalid: Array[Dictionary] = []
	var data := c.snapshot()
	data.selected_brood_caste = "queen"
	invalid.append(data)
	data = c.snapshot()
	data.agents[0].caste = 2
	invalid.append(data)
	data = c.snapshot()
	data.brood[0].erase("caste")
	invalid.append(data)
	data = c.snapshot()
	data.brood[0].caste = "queen"
	invalid.append(data)
	data = c.snapshot()
	data.agents[0].work_job = 242
	invalid.append(data)
	for corrupt in invalid:
		write_save(corrupt)
		check(not target.load_game("user://castes.json") and target.snapshot() == before, "Malformed v12 save was accepted or partially mutated the colony")
	# A real v11 corridor uses the old width-nine encoding. Migration must
	# retain the physical destination even though the current map has 12 slots.
	var old := fixture(1)
	for slot in 9:
		complete(old, "PANTRY_ROOM", slot)
	var a := -1
	var b := -1
	for source in range(1, 9):
		for destination in range(source + 1, 9):
			if old.plan_connection(source, destination):
				a = source
				b = destination
				break
		if a >= 0:
			break
	check(a >= 0, "Could not prepare legacy connection")
	old.agents[0].phase = "digging"
	old.agents[0].work_job = old.work_key()
	data = old.snapshot()
	data.version = 11
	data.erase("selected_brood_caste")
	for agent in data.agents:
		agent.erase("caste")
	data.agents[0].work_job = 100 + a * 9 + b
	write_save(data)
	var migrated := Colony.new()
	check(migrated.load_game("user://castes.json") and migrated.agents[0].work_job == old.work_key() and migrated.agents[0].caste == "worker" and migrated.selected_brood_caste == "worker", "v11 work key or default caste migration failed")
	data.rooms.append({"kind": "PANTRY_ROOM", "slot": 9, "parent": 6, "progress": 1.0})
	write_save(data)
	check(not target.load_game("user://castes.json"), "v11 accepted a site that its format could not contain")

func natural_and_mixed_fifty() -> void:
	var natural := Colony.new()
	natural.advance(95.0)
	complete(natural, "LIVING_ROOM", 0)
	complete(natural, "PANTRY_ROOM", 1)
	for i in 6000:
		natural.tick()
		if natural.workers == 50:
			break
	# Continue through a complete rain interval after reaching the population
	# goal, rather than spending most of the suite on an already stable state.
	natural.advance(180.0)
	check(natural.workers == 50 and natural.agents.size() == 50 and natural.lost_workers == 0, "Fresh queen did not sustain the first fifty ordinary adults")
	var c := fixture(0)
	complete(c, "LIVING_ROOM", 0)
	complete(c, "PANTRY_ROOM", 1)
	complete(c, "REARING_ROOM", 2)
	var chosen := "worker"
	for i in 6400:
		if c.workers >= 5 and chosen == "worker":
			chosen = "nurse"
			c.set_brood_caste(chosen)
		elif c.caste_counts().nurse >= 4 and chosen == "nurse":
			chosen = "soldier"
			c.set_brood_caste(chosen)
		elif c.caste_counts().soldier >= 6 and chosen == "soldier":
			chosen = "done"
			c.set_brood_caste("worker")
		c.tick()
		if c.workers == 50:
			break
	c.advance(180.0)
	var counts := c.caste_counts()
	check(c.workers == 50 and c.agents.size() == 50 and counts.nurse >= 4 and counts.soldier >= 6 and c.lost_workers == 0 and c.food > 0, "Mixed-caste colony did not reach and sustain fifty with real supply jobs")
	var ids: Array = []
	for agent in c.agents:
		check(agent.id not in ids, "Mixed births duplicated a stable agent ID")
		ids.append(agent.id)
	restore(c, "stable fifty-adult mixed colony")

func _initialize() -> void:
	unlock_cost_and_births()
	care_preferences_and_flexibility()
	established_care_handoff()
	guard_and_combat()
	saves_migration_and_validation()
	natural_and_mixed_fifty()
	if failures == 0:
		print("PASS: paid caste development, stable specialist births, real care and combat benefits, functional rearing/guard rooms, physical flexible roles, v12 and v11 migration, malformed rejection, sustainable mixed fifty")
	quit(0 if failures == 0 else 1)
