extends SceneTree

var failures := 0
const QUEEN_JOB_BASE := 100000

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)

func fixture() -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = 2
	c.food = 200
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)
	c.set_work_priority("digging", 2)
	return c

func room(c: Colony, slot: int, parent: int = -2) -> void:
	check(c.plan_room("PANTRY_ROOM", slot, parent), "Could not prepare Queen-link endpoint %d" % slot)
	if not c.room_at(slot).is_empty():
		c.room_at(slot).progress = 1.0

func save_data(data: Dictionary) -> void:
	var file := FileAccess.open("user://queen_connections.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()

func equivalent_state(actual: Variant, expected: Variant) -> bool:
	# JSON retains the exact work IDs and visible geometry, but decimal encoding
	# may round a double's final bit. Keep a subpixel absolute tolerance only.
	if typeof(actual) in [TYPE_INT, TYPE_FLOAT] and typeof(expected) in [TYPE_INT, TYPE_FLOAT]:
		return absf(float(actual) - float(expected)) <= 0.00000001
	if actual is Array and expected is Array:
		if actual.size() != expected.size():
			return false
		for i in actual.size():
			if not equivalent_state(actual[i], expected[i]):
				return false
		return true
	if actual is Dictionary and expected is Dictionary:
		if actual.size() != expected.size():
			return false
		for key in expected:
			if not actual.has(key) or not equivalent_state(actual[key], expected[key]):
				return false
		return true
	return actual == expected

func round_trip(c: Colony, description: String) -> Colony:
	save_data(c.snapshot())
	var restored := Colony.new()
	check(restored.load_game("user://queen_connections.json"), "Queen connection save failed: " + description)
	if not equivalent_state(restored.snapshot(), c.snapshot()):
		var actual := restored.snapshot()
		var expected := c.snapshot()
		for key in expected:
			if not equivalent_state(actual.get(key), expected[key]):
				print("Round-trip mismatch in field: %s" % key)
	check(equivalent_state(restored.snapshot(), c.snapshot()), "Queen connection state changed: " + description)
	return restored

func path_distance(point: Vector2, path: PackedVector2Array, limit: float = INF) -> float:
	var closest := INF
	var walked := 0.0
	for i in range(1, path.size()):
		var segment := path[i - 1].distance_to(path[i])
		var end := path[i] if walked + segment <= limit else path[i - 1].move_toward(path[i], maxf(0, limit - walked))
		closest = minf(closest, point.distance_to(Geometry2D.get_closest_point_to_segment(point, path[i - 1], end)))
		walked += segment
		if walked >= limit:
			break
	return closest

func on_excavated_floor(c: Colony, point: Vector2) -> bool:
	# Soil trips can leave a partly dug royal link via the existing mouth.
	if point.y <= MapLayout.GROUND_Y or path_distance(point, Colony.spoil_surface_path()) <= 13:
		return true
	if Geometry2D.is_point_in_polygon(point, NestArt.royal_outline()):
		return true
	for chamber in c.rooms:
		var slot := int(chamber.slot)
		if c.room_is_open(slot) and (Geometry2D.is_point_in_polygon(point, NestArt.outline(chamber.kind, c.room_center(slot))) or path_distance(point, c.room_segment(slot)) <= 13):
			return true
	for connection in c.connections:
		var path := c.connection_path(int(connection.a), int(connection.b))
		if path_distance(point, path, c._path_length(path) * float(connection.progress)) <= 13:
			return true
	return false

func reject_atomic(c: Colony, data: Dictionary, description: String) -> void:
	var before := c.snapshot()
	save_data(data)
	check(not c.load_game("user://queen_connections.json"), "Malformed Queen connection accepted: " + description)
	check(c.snapshot() == before, "Malformed Queen connection changed the live colony: " + description)

func legacy_shortcut() -> void:
	var c := fixture()
	room(c, 0)
	room(c, 1, 0)
	check(not c.plan_connection(-1, 0), "Queen link duplicated a primary entrance")
	check(not c.plan_connection(-2, 1) and not c.plan_connection(-1, Colony.MAX_ROOM_ID), "Invalid Queen endpoint was accepted")
	var old_path := c.room_access_path(1)
	var old_length := c._path_length(old_path)
	check(c.plan_connection(1, -1), "Could not connect a completed chamber back to Queen room")
	if c.connections.is_empty():
		return
	check(c.connections[0].a == -1 and c.connections[0].b == 1, "Queen connection did not canonicalize its endpoints")
	check(c.work_key() == QUEEN_JOB_BASE + 1, "Queen excavation collided with old work namespaces")
	check(not c.plan_connection(-1, 1), "Duplicate Queen connection was accepted")
	c.advance(Colony.STEP)
	check(c.connections[0].progress == 0 and c.working_diggers() == 0, "Queen link excavated before worker arrival")
	check(c.agents[0].work_delay > 0, "Queen link skipped the physical approach")
	c = round_trip(c, "approach to Queen entrance")
	var motion := AntMotion.new()
	motion.update(c, c.agents, c.elapsed, 0)
	check(motion.path(c.work_key()) == c.work_path(), "Queen work branch followed a different path from the simulation")
	var captured := false
	var visible_work := false
	var delta := 1.0 / 60.0
	for frame in 6000:
		var previous: Dictionary = motion.poses.duplicate(true)
		c.advance(delta)
		motion.update(c, c.agents, c.elapsed, delta)
		for id in motion.poses:
			var pose: Dictionary = motion.poses[id]
			check(Vector2(pose.position).distance_to(previous[id].position) <= AntMotion.SPEED * delta + 0.03, "Queen shortcut made an ant jump through soil")
			check(on_excavated_floor(c, pose.position), "Queen-link worker walked outside the excavated floor")
			visible_work = visible_work or pose.get("working", false)
		if not captured and c.connections[0].progress > 0.2 and c.connections[0].progress < 1:
			var restored := round_trip(c, "partially dug Queen link")
			check(restored.work_key() == c.work_key(), "Reload changed the active Queen work namespace")
			captured = true
		if c.connections[0].progress >= 1:
			break
	check(captured and visible_work and c.connections[0].progress == 1, "Queen link never visibly progressed to completion")
	check(c._path_length(c.room_access_path(1)) < old_length, "Finished Queen link did not shorten the real access route")
	c = round_trip(c, "completed Queen shortcut")
	# Simulated surface cargo and its visible route must use the new royal link.
	var aligned := AntMotion.new()
	aligned.update(c, c.agents, c.elapsed, 0)
	var trip: Dictionary = c.agents[0].duplicate()
	trip.phase = "outbound"
	trip.slot = 1
	trip.forage_site = 0
	for fraction in [0.0, 0.25, 0.5, 0.75, 1.0]:
		trip.travel = fraction
		var goal := aligned._goal(c, trip, c.elapsed)
		check(aligned.point(goal.branch, goal.distance).distance_to(c.worker_route_position(trip, fraction)) < 0.01, "Forager presentation ignored the Queen shortcut")
	var valid := c.snapshot()
	for corruption in ["negative", "unknown", "job", "upper_bound"]:
		var bad := valid.duplicate(true)
		match corruption:
			"negative": bad.connections[0].a = -2
			"unknown": bad.connections[0].b = 127
			"job": bad.agents[0].work_job = QUEEN_JOB_BASE + 127
			"upper_bound": bad.connections[0].b = Colony.MAX_ROOM_ID
		reject_atomic(c, bad, corruption)
	var volume := c.excavated_volume()
	check(c.request_connection_removal(-1, 1), "Could not backfill an optional Queen link")
	c = round_trip(c, "backfilling Queen shortcut")
	for tick in 600:
		if c.connections.is_empty():
			break
		c.advance(Colony.STEP)
	check(c.connections.is_empty(), "Queen shortcut backfill did not finish")
	check(is_equal_approx(c._path_length(c.room_access_path(1)), old_length), "Backfilled Queen shortcut stayed open in navigation")
	check(is_equal_approx(c.excavated_volume(), volume), "Queen shortcut backfill lost historical excavation volume")
	round_trip(c, "removed Queen shortcut")

func deep_and_free_endpoints() -> void:
	var c := fixture()
	room(c, 0)
	room(c, 3, 0)
	check(not MapLayout.can_connect(-1, 3), "Fixture no longer tests a nonlegacy royal route")
	check(c.plan_connection(-1, 3), "Queen cannot connect to a deeper legacy chamber using a safe route")
	if c.connections.is_empty():
		return
	var path := c.connection_path(-1, 3)
	check(path.size() >= 2 and path[0].is_equal_approx(MapLayout.HUB) and path[-1].is_equal_approx(c.room_center(3)), "Deep Queen route has incorrect endpoints")
	check(MapLayout.route_clear(path, c.rooms, [-1, 3]), "Deep Queen route crosses a third chamber or solid rock")
	round_trip(c, "deep legacy Queen route")
	var f := fixture()
	var source := f.plan_room_at("PANTRY_ROOM", Vector2(-140, 620))
	check(source >= MapLayout.SLOT_COUNT, "Could not prepare free Queen-link source")
	if source < 0:
		return
	f.room_at(source).progress = 1.0
	var target := f.plan_room_at("NURSERY_ROOM", Vector2(-500, 600), source)
	check(target >= MapLayout.SLOT_COUNT, "Could not prepare free Queen-link endpoint")
	if target < 0:
		return
	f.room_at(target).progress = 1.0
	check(f.plan_connection(-1, target), "Queen cannot connect to a freely positioned chamber")
	if not f.connections.is_empty():
		check(f.connections[0].has("path"), "Free Queen route was not stored with the connection")
		round_trip(f, "freely positioned Queen route")

func removed_endpoint_releases_queen_diggers() -> void:
	var c := fixture()
	room(c, 0)
	room(c, 1, 0)
	check(c.plan_connection(-1, 1), "Could not prepare a Queen link for endpoint removal")
	if c.connections.is_empty():
		return
	c.advance(Colony.STEP)
	var cancelled_job := QUEEN_JOB_BASE + 1
	check(c.agents.any(func(agent): return int(agent.work_job) == cancelled_job), "Removal fixture has no digger approaching the Queen link")
	check(c.connections[0].progress < 1, "Removal fixture unexpectedly completed its Queen link")
	check(c.request_removal(1), "Could not remove an endpoint of the unfinished Queen link")
	check(c.connections.is_empty(), "Removing an endpoint retained its unfinished Queen link")
	for agent in c.agents:
		check(agent.work_job == -1 and agent.work_delay == 0 and agent.phase != "digging", "Endpoint removal left a digger assigned to a cancelled Queen job")
	# Save immediately: another simulation tick would hide the stale work ID.
	round_trip(c, "endpoint removed during Queen-link approach")

func occupied_shortcut() -> void:
	var c := fixture()
	room(c, 0)
	room(c, 1, 0)
	assert(c.plan_connection(-1, 1))
	c.connections[0].progress = 1.0
	c.food = 20.0
	var carrier: Dictionary = c.agents[0]
	carrier.merge({"phase": "return", "slot": 1, "cargo": 2.0, "forage_site": 0}, true)
	var position := NestArt.point_along(c.connection_path(-1, 1), 0.5)
	carrier.travel = c._project_worker_route(carrier, position)
	check(c.worker_route_position(carrier, carrier.travel).distance_to(position) < 0.01, "Delivery fixture did not use the shortcut")
	c = round_trip(c, "loaded worker inside a Queen shortcut")
	var blocked := not c.request_connection_removal(-1, 1)
	check(blocked, "Backfilling a passage interrupted a loaded worker's route")
	blocked = blocked and not c.request_removal(1)
	check(blocked, "Removing a room bypassed the occupied passage protection")
	if not blocked:
		return
	for i in 200:
		c.tick_workers()
		if c.delivered == 2.0:
			break
	check(c.delivered == 2.0 and c.request_connection_removal(-1, 1), "An unoccupied shortcut did not allow backfilling after delivery")
	check(c.request_removal(1), "An unoccupied shortcut blocked room removal after delivery")

func opening_shortcut_preserves_delivery() -> void:
	var c := fixture()
	room(c, 0)
	room(c, 1, 0)
	assert(c.plan_connection(-1, 1))
	c.connections[0].progress = 0.99
	c.food = 20.0
	var carrier: Dictionary = c.agents[1]
	carrier.merge({"phase": "return", "slot": 1, "cargo": 2.0, "forage_site": 0}, true)
	var before := Colony.SURFACE_FOOD.move_toward(NestArt.surface_tunnel()[-1], 20.0)
	carrier.travel = c._project_worker_route(carrier, before)
	var expected := before.move_toward(NestArt.surface_tunnel()[-1], Colony.WALK_SPEED * Colony.STEP)
	c.agents[0].phase = "digging"
	c.agents[0].work_job = c.work_key()
	c.advance(Colony.STEP)
	check(c.connections[0].progress == 1.0, "The shortcut did not finish during the delivery")
	var after := c.worker_route_position(carrier, carrier.travel)
	check(after.distance_to(expected) < 0.01, "Opening a shortcut moved a returning worker off its expected position on the surface")
	var restored := round_trip(c, "returning worker after Queen shortcut opens")
	check(restored.worker_route_position(restored.agents[1], restored.agents[1].travel).distance_to(after) < 0.01,
		"Reload changed the delivery position after the shortcut opened")

func _initialize() -> void:
	legacy_shortcut()
	deep_and_free_endpoints()
	removed_endpoint_releases_queen_diggers()
	occupied_shortcut()
	opening_shortcut_preserves_delivery()
	if failures == 0:
		print("PASS: Queen optional links, real approach and digging, bounded motion, shortest routes, stable saves, atomic validation, backfilling and immediate save after endpoint removal")
	quit(0 if failures == 0 else 1)
