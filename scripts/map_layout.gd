class_name MapLayout
extends RefCounted

# Keep the first chambers of existing saves in place. Lower chambers sit at
# different depths, with short optional side passages around solid landmarks.
const SLOT_COUNT := 12
const WORLD_LEFT := -960.0
const WORLD_RIGHT := 1440.0
const WORLD_WIDTH := WORLD_RIGHT - WORLD_LEFT
const WORLD_TOP := 128.0
const WORLD_BOTTOM := 1400.0
const GROUND_Y := 267.0
const VIEW_HEIGHT := 399.0
const MAX_SCROLL := WORLD_BOTTOM - WORLD_TOP - VIEW_HEIGHT
const HUB := Vector2(280, 432)
const ROYAL_CENTER := Vector2(240, 420)
const DAMP_SOIL_CENTER := Vector2(-10, 405)
const DAMP_SOIL_RADIUS := Vector2(40, 25)
const CORRIDOR_CLEARANCE := 16.0 # 12 px passage plus its uneven bank.
const ROOM_ENVELOPE := Vector2(81, 50)
const ROYAL_ENVELOPE := Vector2(132, 76)
const PLACEMENT_GAP := 12.0
const ROUTE_GRID_STEP := 24.0
const CENTERS := [Vector2(88, 551), Vector2(240, 551), Vector2(392, 551),
	Vector2(88, 711), Vector2(240, 775), Vector2(392, 695),
	Vector2(88, 935), Vector2(240, 967), Vector2(392, 911),
	Vector2(88, 1167), Vector2(240, 1247), Vector2(392, 1135)]
const ROCKS := [
	{"center": Vector2(55, 330), "radius": Vector2(25, 18), "seed": 2},
	{"center": Vector2(255, 311), "radius": Vector2(29, 19), "seed": 5},
	{"center": Vector2(434, 450), "radius": Vector2(24, 37), "seed": 8},
	{"center": Vector2(33, 490), "radius": Vector2(16, 18), "seed": 11},
	{"center": Vector2(165, 634), "radius": Vector2(24, 21), "seed": 15},
	{"center": Vector2(317, 663), "radius": Vector2(22, 28), "seed": 19},
	{"center": Vector2(155, 820), "radius": Vector2(28, 20), "seed": 23},
	{"center": Vector2(320, 846), "radius": Vector2(20, 24), "seed": 27},
	{"center": Vector2(224, 1038), "radius": Vector2(35, 25), "seed": 31},
	{"center": Vector2(164, 1114), "radius": Vector2(21, 22), "seed": 37},
	{"center": Vector2(331, 1267), "radius": Vector2(23, 21), "seed": 41},
	{"center": Vector2(100, 1357), "radius": Vector2(31, 20), "seed": 43},
	# Wider woodland landmarks are appended so old saves retain every rock.
	{"center": Vector2(-155, 371), "radius": Vector2(32, 24), "seed": 47},
	{"center": Vector2(-361, 512), "radius": Vector2(43, 29), "seed": 51},
	{"center": Vector2(-688, 386), "radius": Vector2(34, 38), "seed": 53},
	{"center": Vector2(-826, 654), "radius": Vector2(42, 27), "seed": 57},
	{"center": Vector2(-521, 769), "radius": Vector2(51, 34), "seed": 61},
	{"center": Vector2(-182, 928), "radius": Vector2(36, 49), "seed": 67},
	{"center": Vector2(-718, 1087), "radius": Vector2(48, 33), "seed": 71},
	{"center": Vector2(-378, 1228), "radius": Vector2(38, 27), "seed": 73},
	{"center": Vector2(637, 389), "radius": Vector2(39, 25), "seed": 79},
	{"center": Vector2(854, 541), "radius": Vector2(31, 43), "seed": 83},
	{"center": Vector2(1208, 394), "radius": Vector2(46, 32), "seed": 89},
	{"center": Vector2(1336, 703), "radius": Vector2(40, 29), "seed": 97},
	{"center": Vector2(1033, 813), "radius": Vector2(48, 36), "seed": 101},
	{"center": Vector2(694, 967), "radius": Vector2(31, 41), "seed": 103},
	{"center": Vector2(1188, 1128), "radius": Vector2(43, 34), "seed": 107},
	{"center": Vector2(851, 1257), "radius": Vector2(47, 28), "seed": 109},
]
static var _segments: Dictionary = {}
static var _access_paths: Dictionary = {}
static var _connections: Dictionary = {}
static var _clearance: Dictionary = {}

static func room_center(slot: int) -> Vector2:
	return CENTERS[slot] if slot >= 0 and slot < SLOT_COUNT else HUB

static func is_damp_soil(point: Vector2) -> bool:
	return ((point - DAMP_SOIL_CENTER) / DAMP_SOIL_RADIUS).length_squared() <= 1.0

static func slot_at_center(center: Vector2) -> int:
	for slot in SLOT_COUNT:
		if room_center(slot).is_equal_approx(center):
			return slot
	return -1

# These helpers describe the original default tree for migration and preview
# tools. A running colony may choose a different reachable neighbouring room.
static func default_parent(slot: int) -> int:
	return slot - 3 if slot >= 3 and slot < SLOT_COUNT else -1

static func branch_parent(slot: int) -> int:
	return default_parent(slot)

static func access_parent(slot: int) -> int:
	return default_parent(slot)

static func parent_position(slot: int) -> Vector2:
	var parent := default_parent(slot)
	if parent >= 0:
		return room_center(parent)
	return Vector2(clampf(room_center(slot).x, 160, 320), 450)

static func _curve(start: Vector2, finish: Vector2, bend: float) -> PackedVector2Array:
	var delta := finish - start
	var side := Vector2(-delta.y, delta.x).normalized()
	var curve := Curve2D.new()
	curve.bake_interval = 3.0
	curve.add_point(start, Vector2.ZERO, delta * 0.33 + side * bend)
	curve.add_point(finish, -delta * 0.30 - side * (bend + (1.0 if bend > 0 else -1.0)), Vector2.ZERO)
	return curve.get_baked_points()

static func segment_to_slot(slot: int) -> PackedVector2Array:
	if slot < 0 or slot >= SLOT_COUNT:
		return PackedVector2Array()
	if not _segments.has(slot):
		if slot < 3:
			# Exact original top entrances keep the established royal junctions.
			var curve := Curve2D.new()
			var start := parent_position(slot)
			var delta := room_center(slot) - start
			var side := Vector2(-delta.y, delta.x).normalized()
			curve.bake_interval = 5.0
			curve.add_point(start, Vector2.ZERO, delta * 0.33 + side * 5)
			curve.add_point(room_center(slot), -delta * 0.30 - side * 6, Vector2.ZERO)
			_segments[slot] = curve.get_baked_points()
		else:
			_segments[slot] = connection_path(default_parent(slot), slot)
	return _segments[slot]

static func _is_candidate(a: int, b: int) -> bool:
	if a == b or a < -1 or b < -1 or a >= SLOT_COUNT or b >= SLOT_COUNT:
		return false
	if a == -1 or b == -1:
		return maxi(a, b) < 3
	var row_gap := absi(a / 3 - b / 3)
	var column_gap := absi(a % 3 - b % 3)
	return row_gap <= 1 and column_gap <= 1 and room_center(a).distance_to(room_center(b)) <= 285

static func _raw_connection(a: int, b: int) -> PackedVector2Array:
	var low := mini(a, b)
	var high := maxi(a, b)
	var key := Vector2i(low, high)
	if not _connections.has(key):
		if low == -1:
			var route := PackedVector2Array([HUB])
			route.append_array(segment_to_slot(high))
			_connections[key] = route
		elif key == Vector2i(1, 5):
			# The upper diagonal skirts the stone below the seed-store level.
			var curve := Curve2D.new()
			curve.bake_interval = 3.0
			curve.add_point(room_center(low), Vector2.ZERO, Vector2(36, 0))
			curve.add_point(Vector2(337, 600), Vector2(-31, -22), Vector2(19, 24))
			curve.add_point(room_center(high), Vector2(-10, -33), Vector2.ZERO)
			_connections[key] = curve.get_baked_points()
		elif key == Vector2i(7, 10):
			# The fourth level bends east of the old deep stone; old landmarks
			# remain in place when an existing colony opens this new route.
			var curve := Curve2D.new()
			curve.bake_interval = 3.0
			curve.add_point(room_center(low), Vector2.ZERO, Vector2(24, 18))
			curve.add_point(Vector2(292, 1041), Vector2(-7, -29), Vector2(-2, 39))
			curve.add_point(Vector2(269, 1157), Vector2(11, -38), Vector2(-15, 42))
			curve.add_point(room_center(high), Vector2(12, -35), Vector2.ZERO)
			_connections[key] = curve.get_baked_points()
		elif key == Vector2i(4, 6):
			# A lower diagonal bends below the left-hand rock before turning.
			var curve := Curve2D.new()
			curve.bake_interval = 3.0
			curve.add_point(room_center(low), Vector2.ZERO, Vector2(0, 32))
			curve.add_point(Vector2(215, 855), Vector2(10, -32), Vector2(-28, 22))
			curve.add_point(room_center(high), Vector2(39, -20), Vector2.ZERO)
			_connections[key] = curve.get_baked_points()
		else:
			var bend := 8.0 if (low + high) % 2 == 0 else -8.0
			_connections[key] = _curve(room_center(low), room_center(high), bend)
	var result: PackedVector2Array = _connections[key]
	if a > b:
		result = result.duplicate()
		result.reverse()
	return result

static func _clear_path(path: PackedVector2Array, a: int, b: int) -> bool:
	for point in path:
		if point.x < CORRIDOR_CLEARANCE or point.x > 480 - CORRIDOR_CLEARANCE or point.y < WORLD_TOP + CORRIDOR_CLEARANCE or point.y > WORLD_BOTTOM - CORRIDOR_CLEARANCE:
			return false
		for rock in ROCKS:
			var relative: Vector2 = (point - rock.center) / (rock.radius + Vector2.ONE * CORRIDOR_CLEARANCE)
			if relative.length_squared() <= 1:
				return false
		for slot in SLOT_COUNT:
			if slot == a or slot == b:
				continue
			var relative := (point - room_center(slot)) / ROOM_ENVELOPE
			if relative.length_squared() <= 1:
				return false
	return true

static func can_connect(a: int, b: int) -> bool:
	if not _is_candidate(a, b):
		return false
	var key := Vector2i(mini(a, b), maxi(a, b))
	if not _clearance.has(key):
		_clearance[key] = _clear_path(_raw_connection(a, b), a, b)
	return _clearance[key]

static func connection_path(a: int, b: int) -> PackedVector2Array:
	return _raw_connection(a, b).duplicate() if can_connect(a, b) else PackedVector2Array()

static func neighbors(slot: int) -> Array[int]:
	var result: Array[int] = []
	if slot < -1 or slot >= SLOT_COUNT:
		return result
	for other in range(-1, SLOT_COUNT):
		if can_connect(slot, other):
			result.append(other)
	return result

static func path_to_slot(slot: int) -> PackedVector2Array:
	if slot < 0 or slot >= SLOT_COUNT:
		return PackedVector2Array([HUB])
	if not _access_paths.has(slot):
		var chain: Array[int] = []
		var current := slot
		while current >= 0:
			chain.push_front(current)
			current = default_parent(current)
		var points := PackedVector2Array([HUB])
		for node in chain:
			for point in segment_to_slot(node):
				if not points[-1].is_equal_approx(point):
					points.append(point)
		_access_paths[slot] = points
	return _access_paths[slot]

# Free-position geometry belongs to the calling colony. These helpers never
# register a room or cache a route globally: two saves can safely share the
# legacy map geometry without sharing their custom chamber positions.
static func position_for(slot: int, rooms: Array) -> Vector2:
	for room in rooms:
		if not room is Dictionary or int(room.get("slot", -2)) != slot:
			continue
		if room.has("x") and room.has("y"):
			var point := Vector2(float(room.x), float(room.y))
			if point.is_finite():
				return point
	return room_center(slot)

static func point_in_rock(point: Vector2, margin: float = 0.0) -> bool:
	for rock in ROCKS:
		if ((point - rock.center) / (rock.radius + Vector2.ONE * margin)).length_squared() <= 1.0:
			return true
	return false

static func placement_error(point: Vector2, rooms: Array, excluded_slot: int = -2, allow_rock: bool = false) -> String:
	if not point.is_finite() or point.x < WORLD_LEFT + ROOM_ENVELOPE.x or point.x > WORLD_RIGHT - ROOM_ENVELOPE.x or point.y > WORLD_BOTTOM - ROOM_ENVELOPE.y:
		return "bounds"
	if point.y < GROUND_Y + ROOM_ENVELOPE.y + PLACEMENT_GAP:
		return "surface"
	if ((point - ROYAL_CENTER) / (ROYAL_ENVELOPE + ROOM_ENVELOPE)).length_squared() <= 1:
		return "royal"
	if not allow_rock:
		for rock in ROCKS:
			var relative: Vector2 = (point - rock.center) / (rock.radius + ROOM_ENVELOPE + Vector2.ONE * PLACEMENT_GAP)
			if relative.length_squared() <= 1:
				return "rock"
	for room in rooms:
		if not room is Dictionary:
			continue
		var slot := int(room.get("slot", -2))
		if slot == excluded_slot:
			continue
		var relative := (point - position_for(slot, rooms)) / (ROOM_ENVELOPE * 2 + Vector2.ONE * PLACEMENT_GAP)
		if relative.length_squared() <= 1:
			return "room"
	return ""

static func _route_obstacles(rooms: Array, excluded_ids: Array, allow_rock: bool = false) -> Array[Dictionary]:
	var obstacles: Array[Dictionary] = []
	if not allow_rock:
		for rock in ROCKS:
			obstacles.append({"center": rock.center, "radius": rock.radius + Vector2.ONE * CORRIDOR_CLEARANCE})
	if not excluded_ids.has(-1):
		obstacles.append({"center": ROYAL_CENTER, "radius": ROYAL_ENVELOPE})
	for room in rooms:
		if not room is Dictionary:
			continue
		var slot := int(room.get("slot", -2))
		if not excluded_ids.has(slot):
			obstacles.append({"center": position_for(slot, rooms), "radius": ROOM_ENVELOPE})
	return obstacles

static func _route_bounds(point: Vector2) -> bool:
	return point.is_finite() and point.x >= WORLD_LEFT + CORRIDOR_CLEARANCE and point.x <= WORLD_RIGHT - CORRIDOR_CLEARANCE and point.y >= GROUND_Y + CORRIDOR_CLEARANCE and point.y <= WORLD_BOTTOM - CORRIDOR_CLEARANCE

static func _segment_clear(start: Vector2, finish: Vector2, obstacles: Array[Dictionary]) -> bool:
	if not _route_bounds(start) or not _route_bounds(finish):
		return false
	for obstacle in obstacles:
		var local_start: Vector2 = (start - obstacle.center) / obstacle.radius
		var local_delta: Vector2 = (finish - start) / obstacle.radius
		var length_squared := local_delta.length_squared()
		var t := clampf(-local_start.dot(local_delta) / length_squared, 0, 1) if length_squared > 0.00001 else 0.0
		if (local_start + local_delta * t).length_squared() <= 1.0:
			return false
	return true

static func _route_is_clear(path: PackedVector2Array, obstacles: Array[Dictionary]) -> bool:
	if path.size() < 2:
		return false
	for i in range(1, path.size()):
		if not _segment_clear(path[i - 1], path[i], obstacles):
			return false
	return true

static func route_clear(path: PackedVector2Array, rooms: Array, excluded_ids: Array = [], allow_rock: bool = false) -> bool:
	return _route_is_clear(path, _route_obstacles(rooms, excluded_ids, allow_rock))

static func _nearest_grid_node(point: Vector2, grid: AStarGrid2D, obstacles: Array[Dictionary]) -> Vector2i:
	var nearest := Vector2i(((point - grid.offset) / grid.cell_size).round())
	var best := Vector2i(-1, -1)
	var distance := INF
	for ring in range(7):
		for y in range(nearest.y - ring, nearest.y + ring + 1):
			for x in range(nearest.x - ring, nearest.x + ring + 1):
				if ring > 0 and absi(x - nearest.x) != ring and absi(y - nearest.y) != ring:
					continue
				var cell := Vector2i(x, y)
				if not grid.region.has_point(cell) or grid.is_point_solid(cell):
					continue
				var position := grid.get_point_position(cell)
				var candidate := point.distance_squared_to(position)
				if candidate < distance and _segment_clear(point, position, obstacles):
					best = cell
					distance = candidate
		if best.x >= 0:
			break
	return best

static func _grid_route(start: Vector2, finish: Vector2, obstacles: Array[Dictionary], step: float) -> PackedVector2Array:
	var origin := Vector2(WORLD_LEFT + CORRIDOR_CLEARANCE, GROUND_Y + CORRIDOR_CLEARANCE)
	var size := Vector2i(floori((WORLD_WIDTH - CORRIDOR_CLEARANCE * 2) / step) + 1, floori((WORLD_BOTTOM - CORRIDOR_CLEARANCE - origin.y) / step) + 1)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.cell_size = Vector2.ONE * step
	grid.offset = origin
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	# Conservative rasterisation protects diagonal steps between cells. Native
	# A* visits the bounded grid; subsequent visibility tests recover clean,
	# short curves instead of exposing staircase-shaped tunnels.
	for obstacle in obstacles:
		var radius: Vector2 = obstacle.radius + Vector2.ONE * step * 0.72
		var first := Vector2i(((obstacle.center - radius - origin) / step).floor())
		var last := Vector2i(((obstacle.center + radius - origin) / step).ceil())
		for y in range(maxi(0, first.y), mini(size.y - 1, last.y) + 1):
			for x in range(maxi(0, first.x), mini(size.x - 1, last.x) + 1):
				var cell := Vector2i(x, y)
				var relative: Vector2 = (grid.get_point_position(cell) - obstacle.center) / radius
				if relative.length_squared() <= 1:
					grid.set_point_solid(cell)
	var first := _nearest_grid_node(start, grid, obstacles)
	var last := _nearest_grid_node(finish, grid, obstacles)
	if first.x < 0 or last.x < 0:
		return PackedVector2Array()
	var cells := grid.get_point_path(first, last)
	if cells.is_empty():
		return PackedVector2Array()
	var route := PackedVector2Array([start])
	for point in cells:
		if not point.is_equal_approx(route[-1]):
			route.append(point)
	if not finish.is_equal_approx(route[-1]):
		route.append(finish)
	return route

static func _simplify_route(path: PackedVector2Array, obstacles: Array[Dictionary]) -> PackedVector2Array:
	var result := PackedVector2Array([path[0]])
	var current := 0
	while current < path.size() - 1:
		var next := path.size() - 1
		while next > current + 1 and not _segment_clear(path[current], path[next], obstacles):
			next -= 1
		result.append(path[next])
		current = next
	return result

static func _round_route(path: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array([path[0]])
	for i in range(1, path.size() - 1):
		var point := path[i]
		var radius := minf(16.0, minf(point.distance_to(path[i - 1]), point.distance_to(path[i + 1])) * 0.25)
		var before := point.move_toward(path[i - 1], radius)
		var after := point.move_toward(path[i + 1], radius)
		result.append(before)
		for j in range(1, 7):
			var t := j / 6.0
			result.append(before.lerp(point, t).lerp(point.lerp(after, t), t))
	result.append(path[-1])
	return result

static func _sample_route(path: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array([path[0]])
	for i in range(1, path.size()):
		var steps := maxi(1, ceili(path[i - 1].distance_to(path[i]) / 3.0))
		for j in range(1, steps + 1):
			var point := path[i - 1].lerp(path[i], float(j) / steps)
			if not point.is_equal_approx(result[-1]):
				result.append(point)
	return result

static func route_between(start: Vector2, finish: Vector2, rooms: Array, excluded_ids: Array = [], allow_rock: bool = false) -> PackedVector2Array:
	if not _route_bounds(start) or not _route_bounds(finish) or start.distance_to(finish) < 1:
		return PackedVector2Array()
	# Canonical orientation guarantees the same tunnel when called backwards.
	var reverse := start.x > finish.x or (is_equal_approx(start.x, finish.x) and start.y > finish.y)
	var low := finish if reverse else start
	var high := start if reverse else finish
	var obstacles := _route_obstacles(rooms, excluded_ids, allow_rock)
	if not _segment_clear(low, low, obstacles) or not _segment_clear(high, high, obstacles):
		return PackedVector2Array()
	var route := PackedVector2Array()
	if _segment_clear(low, high, obstacles):
		var curved := _curve(low, high, minf(12.0, low.distance_to(high) * 0.04))
		route = curved if _route_is_clear(curved, obstacles) else PackedVector2Array([low, high])
	else:
		for step in [ROUTE_GRID_STEP, ROUTE_GRID_STEP * 0.5]:
			var grid_path := _grid_route(low, high, obstacles, step)
			if grid_path.is_empty() or not _route_is_clear(grid_path, obstacles):
				continue
			route = _simplify_route(grid_path, obstacles)
			var rounded := _round_route(route)
			if _route_is_clear(rounded, obstacles):
				route = rounded
			break
	if route.is_empty():
		return route
	route = _sample_route(route)
	if reverse:
		route.reverse()
	return route
