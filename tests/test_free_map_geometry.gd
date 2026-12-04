extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func full_width_route(start: Vector2, finish: Vector2, rooms: Array, excluded: Array) -> PackedVector2Array:
	var route := MapLayout.route_between(start, finish, rooms, excluded)
	check(route.size() > 2, "A valid free-position passage has no route")
	if route.size() < 2:
		return route
	check(route[0].is_equal_approx(start) and route[-1].is_equal_approx(finish), "Free-position route lost its exact tap coordinates")
	check(MapLayout.route_clear(route, rooms, excluded), "Dynamic route fails its own full-width validation")
	var reverse_route := MapLayout.route_between(finish, start, rooms, excluded)
	reverse_route.reverse()
	check(route == reverse_route, "A free-position passage changes geometry in reverse")
	for i in range(1, route.size()):
		check(route[i].is_finite() and route[i - 1].distance_to(route[i]) <= 3.01, "Free-position route contains an invalid or discontinuous step")
	var bank: PackedVector2Array = TunnelArt._visible_geometry(route, 12, 97, 1).outer
	for point in bank:
		check(point.x > MapLayout.WORLD_LEFT and point.x < MapLayout.WORLD_RIGHT and point.y > MapLayout.GROUND_Y and point.y < MapLayout.WORLD_BOTTOM, "Full-width free-position tunnel leaves the world")
		for rock in MapLayout.ROCKS:
			var relative: Vector2 = (point - rock.center) / (rock.radius + Vector2.ONE)
			check(relative.length_squared() > 1, "Full-width free-position tunnel intersects a visible rock")
		for room in rooms:
			if excluded.has(int(room.slot)):
				continue
			var relative := (point - MapLayout.position_for(int(room.slot), rooms)) / Vector2(67, 34)
			check(relative.length_squared() > 1, "Free-position tunnel cuts through a third chamber")
	return route

func _initialize() -> void:
	var left := Vector2(-520.75, 550.25)
	var right := Vector2(1320.5, 900.75)
	check(MapLayout.placement_error(left, []) == "" and MapLayout.placement_error(right, []) == "", "Wide map rejects valid arbitrary tap positions")
	check(MapLayout.placement_error(Vector2(MapLayout.WORLD_LEFT + 30, 600), []) == "bounds", "A room can leave the west map boundary")
	check(MapLayout.placement_error(Vector2(900, 290), []) == "surface", "An underground chamber can be built above ground")
	check(MapLayout.placement_error(MapLayout.ROYAL_CENTER, []) == "royal", "Free placement can overwrite the queen")
	check(MapLayout.placement_error(MapLayout.ROCKS[-1].center, []) == "rock", "Free placement can overwrite a wide-map rock")
	var rooms: Array = [{"slot": 12, "x": left.x, "y": left.y}, {"slot": 13, "x": right.x, "y": right.y}]
	check(MapLayout.position_for(12, rooms) == left and MapLayout.position_for(13, rooms) == right, "Custom room positions were snapped to a grid")
	check(MapLayout.position_for(0, rooms) == Vector2(88, 551), "Legacy room lookup changed when custom positions were added")
	check(MapLayout.placement_error(left + Vector2(30, 15), rooms) == "room", "Free-position chambers can overlap")
	check(MapLayout.placement_error(left, rooms, 12) == "", "A room cannot validate its own saved position")
	full_width_route(MapLayout.HUB, left, rooms, [-1, 12])
	full_width_route(left, right, rooms, [12, 13])
	full_width_route(Vector2(0, 420), Vector2(500, 420), [], [])
	var blockers: Array = [{"slot": 12, "x": -700.0, "y": 690.0}, {"slot": 13, "x": -200.0, "y": 690.0}, {"slot": 14, "x": -450.0, "y": 690.0}]
	var before := blockers.duplicate(true)
	var original_route := full_width_route(Vector2(-700, 690), Vector2(-200, 690), blockers, [12, 13])
	var other_save := blockers.duplicate(true)
	other_save[2].y = 430.0
	var other_route := MapLayout.route_between(Vector2(-700, 690), Vector2(-200, 690), other_save, [12, 13])
	check(other_route != original_route, "Snapshot fixture does not exercise different room layouts")
	check(MapLayout.route_between(Vector2(-700, 690), Vector2(-200, 690), blockers, [12, 13]) == original_route, "A second colony changed the first colony's route geometry")
	check(blockers == before, "Routing mutated the calling colony's room dictionaries")
	# A dense save exercises the route planner at the colony's room limit.
	# The planner must go around real rooms without a mutable global registry.
	var dense_rooms: Array = []
	for y in range(360, 1341, 140):
		for x in range(-860, 1301, 180):
			if dense_rooms.size() < 64 and MapLayout.placement_error(Vector2(x, y), dense_rooms) == "":
				dense_rooms.append({"slot": 12 + dense_rooms.size(), "x": float(x), "y": float(y)})
	check(dense_rooms.size() == 64, "Dense routing fixture did not reach the room limit")
	if dense_rooms.size() == 64:
		var dense_start := MapLayout.position_for(12, dense_rooms)
		var dense_finish := MapLayout.position_for(75, dense_rooms)
		var dense_route := MapLayout.route_between(dense_start, dense_finish, dense_rooms, [12, 75])
		check(dense_route.size() > 2 and MapLayout.route_clear(dense_route, dense_rooms, [12, 75]), "Dense colony cannot route around its own chambers")
	check(MapLayout.route_between(MapLayout.ROCKS[0].center, left, rooms, [-1, 12]).is_empty(), "A route escaped from inside solid rock")
	check(MapLayout.route_between(Vector2(NAN, 600), left, rooms, [-1, 12]).is_empty(), "Invalid coordinates reached the route planner")
	var old_edges := 0
	for a in range(-1, MapLayout.SLOT_COUNT):
		for b in MapLayout.neighbors(a):
			if a < b:
				old_edges += 1
	check(old_edges == 23, "Width expansion changed a legacy passage")
	var camera := MapCamera.new()
	check(camera.world_to_view(Vector2(88, 551)).is_equal_approx(Vector2(110.8, 359.55)), "Wider world moved the founding view")
	var original_x := camera.scroll.x
	camera.pan_by(Vector2(220, 0))
	check(camera.scroll.x < original_x, "Wider map cannot pan west from the founding view")
	camera.reset()
	camera.pan_by(Vector2(-220, 0))
	check(camera.scroll.x > original_x, "Wider map cannot pan east from the founding view")
	var anchor := Vector2(189, 207)
	var fixed := camera.view_to_world(anchor)
	camera.zoom_at(1.5, anchor)
	check(camera.world_to_view(fixed).distance_to(anchor) < 0.001, "Wide-map pinch moved the point under the fingers")
	camera.fit_world()
	for point in [MapCamera.WORLD.position, MapCamera.WORLD.end]:
		var screen := camera.world_to_view(point)
		check(screen.x >= -0.001 and screen.x <= 480.001 and screen.y >= -0.001 and screen.y <= MapLayout.VIEW_HEIGHT + 0.001, "Overview crops the wider map")
	check(is_equal_approx(camera.zoom, 0.2), "Wide map overview does not fit its entire width")
	if failures == 0:
		print("PASS: arbitrary exact coordinates, wide-map pan/overview, deterministic obstacle-aware full-width paths, protected royal/rocks/rooms and isolated colony snapshots")
	quit(0 if failures == 0 else 1)
