extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func ready_colony() -> Colony:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_progress = 1
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.food = 500
	colony.lay_clock = 0
	colony.workers = 2
	colony.gather_priority = false
	colony.sync_agents()
	return colony

func complete_room(colony: Colony, slot: int, parent: int = -2) -> void:
	check(colony.plan_room("PANTRY_ROOM", slot, parent), "Room %d could not be planned from %d" % [slot, parent])
	if not colony.room_at(slot).is_empty():
		colony.room_at(slot).progress = 1.0

func save_data(data: Dictionary) -> void:
	var file := FileAccess.open("user://connection_test.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()

func round_trip(colony: Colony, description: String) -> Colony:
	save_data(colony.snapshot())
	var restored := Colony.new()
	check(restored.load_game("user://connection_test.json"), "Save failed to restore: " + description)
	check(JSON.stringify(restored.snapshot()) == JSON.stringify(colony.snapshot()), "Save changed physical state: " + description)
	return restored

func _initialize() -> void:
	var c := ready_colony()
	check(not c.plan_room("PANTRY_ROOM", 8), "An isolated deep room was accepted")
	complete_room(c, 0)
	check(c.can_access_slot(1, 0), "A safe lateral neighbor was not accessible")
	check(not c.can_access_slot(8, 0), "A long invalid jump was accessible")
	check(c.plan_room("NURSERY_ROOM", 1, 0), "Lateral room was not accepted")
	check(c.room_parent(c.room_at(1)) == 0, "Chosen lateral source was lost")
	var segment := c.room_segment(1)
	check(segment[0].is_equal_approx(MapLayout.room_center(0)) and segment[-1].is_equal_approx(MapLayout.room_center(1)), "Room segment ignored its chosen parent")
	var original := c.room_access_path(1)
	var reversed := original.duplicate()
	reversed.reverse()
	check(c.room_access_path(1) == original, "External reverse mutated a cached route")
	c.advance(Colony.STEP)
	check(c.diggers() == 2 and c.working_diggers() == 0, "Workers started work before walking to the excavation")
	check(c.room_at(1).progress == 0 and c.agents[0].work_delay > 0, "Excavation appeared before arrival")
	c = round_trip(c, "travelling to the excavation")
	var had_delay := float(c.agents[0].work_delay)
	c.advance(Colony.STEP)
	check(c.agents[0].work_delay < had_delay and c.room_at(1).progress == 0, "Arrival countdown did not survive loading")
	for i in 400:
		if c.room_at(1).progress >= 1:
			break
		c.advance(Colony.STEP)
	check(c.room_at(1).progress == 1, "Lateral excavation never finished")
	check(not c.request_removal(0), "Primary parent removal stranded a chamber")
	complete_room(c, 2)
	check(not c.plan_connection(0, 1), "Duplicate primary passage was accepted")
	check(not c.plan_connection(0, 8), "Distant/empty corridor endpoint was accepted")
	var old_length := c._path_length(c.room_access_path(1))
	var revision := c.topology_revision
	check(c.plan_connection(1, 2), "Safe lateral corridor could not be planned")
	check(c.active_job().type == "connection" and c.work_key() >= 100, "Corridor did not enter excavation queue")
	check(c.work_front().is_equal_approx(MapLayout.room_center(1)), "Corridor started at the wrong endpoint")
	c.advance(Colony.STEP)
	check(c.connections[0].progress == 0 and c.working_diggers() == 0, "New corridor skipped worker approach")
	c = round_trip(c, "planned lateral corridor")
	revision = c.topology_revision
	for i in 400:
		if c.connections[0].progress >= 1:
			break
		c.advance(Colony.STEP)
	check(c.connections[0].progress == 1, "Corridor excavation never completed")
	check(c.topology_revision > revision, "Completed passage left stale navigation caches")
	check(c._path_length(c.room_access_path(1)) < old_length, "Completed corridor did not become an actual shorter navigation route")
	var volume := c.excavated_volume()
	check(c.request_connection_removal(1, 2) and c.connections[0].removing, "Finished corridor did not queue backfilling")
	c = round_trip(c, "backfilling corridor")
	for i in 400:
		if c.connections.is_empty():
			break
		c.advance(Colony.STEP)
	check(c.connections.is_empty(), "Corridor backfilling never freed its site")
	check(is_equal_approx(c.excavated_volume(), volume), "Backfilling destroyed historical excavation volume")
	check(is_equal_approx(c._path_length(c.room_access_path(1)), old_length), "Removed corridor remained usable for navigation")
	var legacy := c.snapshot()
	legacy.version = 8
	legacy.erase("connections")
	legacy.erase("work_priorities")
	legacy.erase("stock_tended_at")
	for room in legacy.rooms:
		room.erase("parent")
	for agent in legacy.agents:
		agent.erase("work_job")
		agent.erase("work_delay")
		agent.erase("task_delay")
		# A v8 colony cannot contain jobs introduced with working priorities.
		# Convert only these fixture jobs; existing cargo and old phases stay exact.
		if agent.phase == "spoil":
			# Version 8 had no physical soil cargo; its excavated volume
			# was surfaced instantly. Construct a genuine legacy worker.
			agent.erase("spoil_path")
			agent.cargo = 0.0
			agent.cargo_kind = "plant"
			agent.phase = "idle"
			agent.slot = c.storage_slot()
			agent.timer = 0.0
			agent.travel = 0.0
		if agent.phase in ["nursing", "guarding", "tending_stock"]:
			agent.phase = "idle"
			agent.slot = c.storage_slot()
			agent.timer = 0.0
			agent.travel = 0.0
			agent.expedition = false
	save_data(legacy)
	var migrated := Colony.new()
	var migration_ok := migrated.load_game("user://connection_test.json")
	check(migration_ok, "Version 8 migration failed")
	if not migration_ok:
		quit(1)
		return
	check(migrated.room_parent(migrated.room_at(1)) == -1 and migrated.connections.is_empty(), "Legacy primary branches were not preserved")
	var valid := migrated.snapshot()
	for corruption in ["parent", "delay", "connection"]:
		var broken := valid.duplicate(true)
		match corruption:
			"parent": broken.rooms[0].parent = 0
			"delay": broken.agents[0].work_delay = -1
			"connection": broken.connections = [{"a": 0, "b": 8, "progress": 1.0}]
		save_data(broken)
		check(not Colony.new().load_game("user://connection_test.json"), "Invalid %s was accepted" % corruption)
	if failures == 0:
		print("PASS: lateral room parents, arrival-gated excavation, finite corridor queue/backfill, shortest graph routes, immutable caches, v9 round trips and v8 migration")
	quit(0 if failures == 0 else 1)
