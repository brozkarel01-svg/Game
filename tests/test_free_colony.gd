extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func fixture(count: int = 6):
	var c = Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = count
	c.food = 30.0
	c.sync_agents()
	return c

func disable(c) -> void:
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)

func complete(c, kind: String, slot: int) -> void:
	check(c.plan_room(kind, slot), "Could not prepare " + kind)
	if not c.rooms.is_empty():
		c.rooms[-1].progress = 1.0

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

func write_data(data: Dictionary) -> void:
	var file := FileAccess.open("user://free_colony.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()

func restore(c, label: String):
	check(c.save_game("user://free_colony.json") == OK, "Could not save " + label)
	var loaded = Colony.new()
	check(loaded.load_game("user://free_colony.json"), "Could not load " + label)
	check(same_state(c.snapshot(), loaded.snapshot()), "Save changed " + label)
	return loaded

func placement_and_saved_graph() -> void:
	var c = fixture()
	disable(c)
	var point := Vector2(-120, 575)
	check(c.placement_error("PANTRY_ROOM", point, -1) == "", "Clear off-grid woodland placement rejected")
	var a: int = c.plan_room_at("PANTRY_ROOM", point, -1)
	check(a >= 12 and a < 128 and c.room_center(a).is_equal_approx(point), "Free placement did not save its independent ID and coordinates")
	if a < 0:
		return
	check(c.plan_room_at("NURSERY_ROOM", point, -1) == -1, "Overlapping free room accepted")
	check(c.plan_room_at("PANTRY_ROOM", Vector2(-320, 760), a) == -1, "Unfinished parent allowed an unreachable new room")
	check(c.placement_error("PANTRY_ROOM", MapLayout.ROCKS[0].center, -1) != "", "Rock placement was accepted")
	check(c.placement_error("PANTRY_ROOM", Vector2(MapLayout.WORLD_LEFT - 10, 600), -1) != "", "Outside-world placement was accepted")
	c.room_at(a).progress = 1.0
	var b: int = c.plan_room_at("NURSERY_ROOM", Vector2(-320, 760), a)
	check(b >= 12 and b != a, "Completed free parent did not unlock adjacent excavation")
	if b < 0:
		return
	c.room_at(b).progress = 1.0
	var d: int = c.plan_room_at("LIVING_ROOM", Vector2(-60, 850), b)
	check(d >= 12 and d != b and d != a, "Third independently positioned chamber failed")
	if d < 0:
		return
	c.room_at(d).progress = 1.0
	check(c.plan_connection(a, d), "Optional free-room passage failed")
	var path: PackedVector2Array = c.connection_path(a, d)
	check(path.size() > 2 and path[0].is_equal_approx(c.room_center(a)) and path[-1].is_equal_approx(c.room_center(d)), "Free passage did not connect actual chamber centers")
	c.agents[0].phase = "digging"
	c.agents[0].work_job = c.work_key()
	c.agents[0].work_delay = 3.0
	c.agents[0].slot = a
	var loaded = restore(c, "custom rooms and unfinished optional connection")
	check(loaded.room_center(b).is_equal_approx(Vector2(-320, 760)) and loaded.room_access_path(d).has(loaded.room_center(b)), "Restored custom branch lost its physical route")
	var before: Dictionary = loaded.snapshot()
	for property in ["x", "y"]:
		var broken: Dictionary = before.duplicate(true)
		broken.rooms[0][property] = "invalid"
		write_data(broken)
		check(not loaded.load_game("user://free_colony.json") and same_state(loaded.snapshot(), before), "Invalid custom coordinates were accepted or mutated live state")
	var later_null := before.duplicate(true)
	later_null.rooms.append(null)
	write_data(later_null)
	check(not loaded.load_game("user://free_colony.json") and same_state(loaded.snapshot(),before), "Malformed later room reached geometry helpers or mutated live state")
	var crossed_rock := before.duplicate(true)
	crossed_rock.rooms[0].path[1] = [MapLayout.ROCKS[0].center.x,MapLayout.ROCKS[0].center.y]
	write_data(crossed_rock)
	check(not loaded.load_game("user://free_colony.json") and same_state(loaded.snapshot(),before), "Saved route crossing a rock was accepted")

func specialist_work_and_real_capacity() -> void:
	var ordinary = fixture(1)
	var digger = fixture(1)
	for c in [ordinary, digger]:
		disable(c)
		c.set_work_priority("digging", 2)
		check(c.plan_room("PANTRY_ROOM", 0), "Could not prepare excavation comparison")
		c.rooms[0].progress = 0.55
		c.agents[0].phase = "digging"
		c.agents[0].work_job = c.work_key()
		c.agents[0].work_delay = 0.0
	digger.agents[0].caste = "digger"
	ordinary.tick()
	digger.tick()
	var standard: float = ordinary.rooms[0].progress - 0.55
	var specialized: float = digger.rooms[0].progress - 0.55
	check(standard > 0 and is_equal_approx(specialized, standard * 1.5), "Digger did not perform 1.5 times actual excavation")
	for caste in ["worker", "carrier"]:
		var c = fixture(1)
		disable(c)
		c.set_work_priority("foraging",1)
		c.agents[0].caste = caste
		c.agents[0].phase = "collect"
		c.agents[0].travel = 1.0
		c.agents[0].timer = 0.0
		c.surface_food = 10.0
		c.tick_workers()
		var expected := 3.0 if caste == "carrier" else 2.0
		check(c.agents[0].cargo == expected, "Actual pickup ignored " + caste + " cargo capacity")
		check(is_equal_approx(c.surface_food + c.agents[0].cargo, 10.0), "Cargo pickup invented or destroyed surface food")
		restore(c, "loaded " + caste)

func manual_arrival_and_loaded_handoff() -> void:
	var c = fixture(6)
	complete(c, "NURSERY_ROOM", 0)
	complete(c, "GUARD_ROOM", 1)
	complete(c, "PANTRY_ROOM", 2)
	disable(c)
	c.set_assignment_mode(true)
	c.brood = [{"id": 1, "caste": "worker", "stage": 1, "age": 0.0}]
	c.next_brood_id = 2
	var nurse: Dictionary = c.agents[0]
	var guard: Dictionary = c.agents[1]
	check(c.assign_agent_to_room(nurse.id, 0) and c.assign_agent_to_room(guard.id, 1), "Valid manual chamber assignment failed")
	check(not c.assign_agent_to_room(99999, 0) and not c.assign_agent_to_room(nurse.id, 127), "Invalid worker or room assignment accepted")
	c.tick_workers()
	check(nurse.phase == "nursing" and nurse.slot == 0 and nurse.task_delay > 0 and c.brood_care_bonus() == 0, "Manual nursery work skipped physical arrival")
	check(guard.phase == "guarding" and guard.slot == 1 and guard.task_delay > 0, "Manual guard did not travel to its selected room")
	for i in 240:
		c.tick_workers()
		if nurse.task_delay <= 0 and guard.task_delay <= 0:
			break
	check(c.brood_care_bonus() > 0 and c.guard_position(guard).distance_to(c.room_center(1)) < 70, "Arrived manual workers did not serve the selected chamber")
	var carrier: Dictionary = c.agents[2]
	carrier.caste = "carrier"
	carrier.phase = "return"
	carrier.slot = 2
	carrier.travel = 0.2
	carrier.cargo = 3.0
	var before: float = c.delivered
	check(c.assign_agent_to_room(carrier.id, 0), "Loaded carrier could not reserve a future job")
	c.tick_workers()
	check(carrier.phase == "return" and carrier.cargo == 3.0, "Manual assignment interrupted loaded cargo")
	for i in 320:
		c.tick_workers()
		if carrier.phase == "nursing":
			break
	check(carrier.phase == "nursing" and carrier.cargo == 0 and is_equal_approx(c.delivered - before, 3.0 * Colony.FOOD_STORE_KEEP), "Loaded worker did not finish delivery before entering its reserved task")
	restore(c, "manual assignments and physical station travel")
	check(c.unassign_agent(carrier.id), "Could not remove manual reservation")
	c.set_assignment_mode(false)
	check(not c.assignment_manual and carrier.assigned_room == -1 and nurse.assigned_room == 0, "Auto mode did not preserve existing reservations for later use")
	check(c.request_removal(1) and guard.phase == "idle" and guard.assigned_room == -1, "Removing a manually staffed guard post left a phantom assignment")
	restore(c,"removed manual guard post")
	var local = fixture(1)
	complete(local,"LIVING_ROOM",0)
	disable(local)
	local.set_assignment_mode(true)
	local.assign_agent_to_room(local.agents[0].id,0)
	local.tick_workers()
	check(local.agents[0].phase == "room_service" and local.agents[0].task_delay > 0,"Living-room reservation did not start a physical local visit")
	for i in 150:
		local.tick_workers()
	check(local.delivered == 0 and local.food == 30.0,"Local room service invented food")
	restore(local,"local living-room service")

func manual_pantry_supplies() -> void:
	var c = fixture(1)
	complete(c,"PANTRY_ROOM",0)
	disable(c)
	c.set_assignment_mode(true)
	c.agents[0].caste = "carrier"
	c.assign_agent_to_room(c.agents[0].id,0)
	var before: float = c.food
	for i in 500:
		c.tick_workers()
		if c.delivered >= 3:
			break
	check(c.delivered >= 3 and c.food > before,"Manual pantry reservation obeyed an unrelated automatic Off instead of supplying the selected pantry")
	restore(c,"manual pantry carrier with automatic priorities Off")

func mining_and_lining_conservation() -> void:
	var c = fixture(2)
	complete(c, "MINE_ROOM", 0)
	disable(c)
	c.set_assignment_mode(true)
	check(not c.resource_patches.is_empty(), "No finite underground resources exist")
	if c.resource_patches.is_empty():
		return
	# A known nearby deposit provides a bounded physical mining fixture. Keep
	# the complete patch schema and alter only its position, stock and discovery.
	var patch: Dictionary = c.resource_patches[0]
	patch.kind = "clay"
	patch.x = c.room_center(0).x + 12.0
	patch.y = c.room_center(0).y
	patch.remaining = 7.0
	patch.discovered = false
	var miner: Dictionary = c.agents[0]
	check(c.assign_agent_to_room(miner.id, 0), "Could not assign miner")
	var saw_cargo := false
	for i in 1200:
		c.tick_workers()
		saw_cargo = saw_cargo or (miner.cargo_kind == "clay" and miner.cargo > 0)
		var carried := 0.0
		for ant in c.agents:
			if ant.cargo_kind == "clay":
				carried += float(ant.cargo)
		check(is_equal_approx(patch.remaining + c.clay_stock + carried, 7.0), "Finite mining duplicated or lost clay")
		if patch.remaining == 0 and carried == 0:
			break
	check(saw_cargo and patch.remaining == 0 and is_equal_approx(c.clay_stock, 7.0), "Mine did not haul and deposit finite underground stock")
	restore(c, "exhausted resource and real mined clay")
	var valid: Dictionary = c.snapshot()
	var bad_patches: Array = []
	var invalid := valid.duplicate(true)
	invalid.resource_patches[0].id = 64
	bad_patches.append(invalid)
	invalid = valid.duplicate(true)
	invalid.resource_patches[0].access_path[0] = [-700.0,1300.0]
	bad_patches.append(invalid)
	invalid = valid.duplicate(true)
	invalid.resource_patches[0].access_path.insert(1,[-700.0,1300.0])
	bad_patches.append(invalid)
	invalid = valid.duplicate(true)
	invalid.resource_patches[0].access_slot = 127
	bad_patches.append(invalid)
	for corrupt in bad_patches:
		write_data(corrupt)
		check(not c.load_game("user://free_colony.json") and same_state(c.snapshot(),valid),"Invalid underground access was accepted or mutated live state")
	check(c.request_removal(0) and not patch.discovered and patch.access_path.is_empty() and patch.access_slot == -1,"Removed mine left a route through backfilled soil")
	restore(c,"removed exhausted mine")
	var lined = fixture(1)
	var bare = fixture(1)
	for target in [lined, bare]:
		disable(target)
		target.set_work_priority("digging", 2)
		check(target.plan_room("PANTRY_ROOM", 0), "Could not prepare lining comparison")
		target.rooms[0].progress = 0.55
		target.agents[0].phase = "digging"
		target.agents[0].work_job = target.work_key()
		target.agents[0].work_delay = 0.0
	lined.clay_stock = 7.0
	lined.tick()
	bare.tick()
	check(is_equal_approx(lined.rooms[0].progress - 0.55, (bare.rooms[0].progress - 0.55) * 1.2), "Real clay did not speed excavation by twenty percent")
	check(lined.clay_stock < 7.0 and lined.lining_spent > 0 and is_equal_approx(lined.clay_stock + lined.lining_spent, 7.0), "Lining speed consumed no clay or broke conservation")

func nutrient_mining_pipeline() -> void:
	var c = fixture(1)
	complete(c,"MINE_ROOM",0)
	complete(c,"PROCESSING_ROOM",1)
	disable(c)
	c.set_assignment_mode(true)
	var patch: Dictionary = c.resource_patches[0]
	patch.kind = "protein"
	patch.x = c.room_center(0).x + 12
	patch.y = c.room_center(0).y
	patch.remaining = 5.0
	c.assign_agent_to_room(c.agents[0].id,0)
	var checked_cargo := false
	for i in 900:
		c.tick_workers()
		var carried := float(c.agents[0].cargo) if c.agents[0].cargo_kind == "protein" else 0.0
		check(is_equal_approx(patch.remaining + c.raw_protein + carried,5.0),"Finite underground nutrients duplicated during hauling")
		if carried > 0 and not checked_cargo:
			restore(c,"loaded underground nutrient carrier")
			checked_cargo = true
		if patch.remaining == 0 and carried == 0:
			break
	check(checked_cargo and c.raw_protein == 5.0,"Mine did not deliver its finite nutrient stock")
	c.assign_agent_to_room(c.agents[0].id,1)
	var food_before: float = c.food
	for i in 600:
		c.tick_workers()
		check(is_equal_approx(c.raw_protein + c.protein_food + float(c.agents[0].processing_amount),5.0),"Processing underground nutrients broke conservation")
		if c.protein_food == 5.0:
			break
	check(c.raw_protein == 0 and c.protein_food == 5.0 and c.food == food_before + 5.0,"Underground nutrients did not become actual usable food")
	restore(c,"completed underground nutrient processing")

func busy_optional_resource_access() -> void:
	var c = fixture(1)
	complete(c,"PANTRY_ROOM",0)
	complete(c,"MINE_ROOM",1)
	check(c.plan_connection(0,1),"Could not prepare resource loop")
	c.connections[0].progress = 1.0
	disable(c)
	c.set_assignment_mode(true)
	var edge: PackedVector2Array = c.connection_path(0,1)
	var point := NestArt.point_along(edge,0.5)
	var patch: Dictionary = c.resource_patches[0]
	patch.x = point.x
	patch.y = point.y
	patch.remaining = 7.0
	patch.discovered = false
	c.assign_agent_to_room(c.agents[0].id,1)
	c.tick_workers()
	check(patch.discovered and c.agents[0].phase == "mining_outbound","Completed optional passage did not reveal its finite resource")
	check(not c.request_connection_removal(0,1),"An occupied resource haul route was backfilled under its worker")
	restore(c,"busy optional resource access")
	c.unassign_agent(c.agents[0].id)
	for i in 700:
		c.tick_workers()
		if c.agents[0].phase == "idle":
			break
	check(c.clay_stock == 2.0 and patch.remaining == 5.0,"Completing an occupied haul lost finite clay")
	check(c.request_connection_removal(0,1),"Unoccupied optional resource passage could not be removed")
	check(not patch.discovered and patch.access_path.is_empty() and patch.remaining == 5.0,"Backfilled optional passage retained a phantom mining route or lost unmined stock")
	restore(c,"backfilled optional resource access")

func feasible_default_resources() -> void:
	for patch in Colony.DEFAULT_RESOURCE_PATCHES:
		check(MapLayout.placement_error(Vector2(float(patch.x),float(patch.y)),[]) == "","Default finite resource is trapped in unexcavatable terrain: " + str(patch.id))

func migrate_v12_connection() -> void:
	var old = fixture(1)
	for slot in 12:
		complete(old, "PANTRY_ROOM", slot)
	check(old.plan_connection(9, 10), "Could not prepare v12 corridor")
	old.agents[0].phase = "digging"
	old.agents[0].work_job = old.work_key()
	var data: Dictionary = old.snapshot()
	data.version = 12
	for key in ["assignment_manual", "resource_patches", "clay_stock", "lining_spent"]:
		data.erase(key)
	for agent in data.agents:
		for key in ["assigned_room", "resource_id"]:
			agent.erase(key)
	data.agents[0].work_job = 100 + 9 * 12 + 10
	write_data(data)
	var migrated = Colony.new()
	check(migrated.load_game("user://free_colony.json"), "Valid v12 save did not migrate")
	check(migrated.agents[0].work_job == old.work_key() and not migrated.assignment_manual and migrated.agents[0].assigned_room == -1, "v12 migration lost the corridor or invented manual reservations")

func _initialize() -> void:
	placement_and_saved_graph()
	specialist_work_and_real_capacity()
	manual_arrival_and_loaded_handoff()
	manual_pantry_supplies()
	mining_and_lining_conservation()
	nutrient_mining_pipeline()
	busy_optional_resource_access()
	feasible_default_resources()
	migrate_v12_connection()
	if failures == 0:
		print("PASS: independent free placement and saved routes, v12 corridor migration, actual digger/carrier benefits, deferred manual physical work, finite mining and consumed clay lining")
	quit(0 if failures == 0 else 1)
