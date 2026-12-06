class_name NestArt
extends RefCounted

# All room silhouettes fit inside a 132 x 64 tap target and meet their tunnel at
# the centre. The stepped radii create separate alcoves, rather than three ovals.
static func outline(kind: String, center: Vector2, growth: float = 1.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	if kind == "PROCESSING_ROOM":
		# A broad, faceted cutting chamber with two shallow work bays.
		var corners := PackedVector2Array([Vector2(-62, -9), Vector2(-47, -23), Vector2(-21, -25), Vector2(-8, -20), Vector2(18, -24), Vector2(46, -21), Vector2(62, -5), Vector2(60, 14), Vector2(39, 25), Vector2(14, 22), Vector2(-11, 27), Vector2(-45, 22), Vector2(-62, 9)])
		for point in corners:
			points.append(center + point * growth)
		return points
	if kind == "GUARD_ROOM":
		# Uneven, chisel-like recesses provide dark waiting niches around a
		# clear central route. There are no straight built walls or furniture.
		var corners := PackedVector2Array([Vector2(-61, -14), Vector2(-47, -26), Vector2(-25, -26), Vector2(-14, -18), Vector2(4, -23), Vector2(28, -25), Vector2(47, -18), Vector2(62, -5), Vector2(57, 13), Vector2(37, 26), Vector2(18, 24), Vector2(7, 17), Vector2(-14, 26), Vector2(-38, 24), Vector2(-58, 10)])
		for point in corners:
			points.append(center + point * growth)
		return points
	for i in 64:
		var angle := TAU * i / 64.0
		var radius := Vector2(60, 27)
		var scallop := 1.0
		match kind:
			"NURSERY_ROOM":
				scallop = 0.95 + 0.055 * cos(angle * 3 + PI / 2) + 0.025 * sin(angle * 5)
				radius = Vector2(59, 30)
			"FUNGUS_FARM":
				scallop = 0.92 + 0.06 * cos(angle * 4) + 0.025 * sin(angle * 3)
				radius = Vector2(62,30)
			"REARING_ROOM":
				# Two warm lobes join at a sheltered neck, visibly separate from
				# the nursery's three shallow scallops.
				scallop = 0.91 + 0.10 * cos(angle * 2) + 0.025 * sin(angle * 5)
				radius = Vector2(62, 33)
			"MINE_ROOM":
				# A root larder has one broad gathering pocket and a smaller
				# sheltered mineral bay, rather than a regular built workshop.
				scallop = 0.92 + 0.065 * cos(angle * 3 - 0.7) + 0.055 * sin(angle)
				radius = Vector2(61, 30)
			"ROOT_HOLLOW":
				scallop = 0.94 + 0.09 * cos(angle * 3 - 0.7) + 0.05 * sin(angle * 5)
				radius = Vector2(35, 18)
			"PANTRY_ROOM":
				scallop = 0.91 + 0.075 * cos(angle * 4) + 0.02 * sin(angle * 3)
				radius = Vector2(65, 28)
			"LIVING_ROOM":
				scallop = 0.95 + 0.045 * cos(angle * 5) + 0.035 * sin(angle * 3)
				radius = Vector2(63, 28)
			"VENTILATION_ROOM":
				scallop = 0.88 + 0.12 * cos(angle * 3 - PI / 2)
				radius = Vector2(48, 32)
			"REFUSE_ROOM":
				scallop = 0.91 + 0.07 * sin(angle * 3 + 0.6) + 0.05 * cos(angle)
				radius = Vector2(58, 27)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius * scallop * growth)
	return points

static func tint(kind: String) -> Color:
	match kind:
		"NURSERY_ROOM": return Color("d9c398")
		"FUNGUS_FARM": return Color("bfc39a")
		"REARING_ROOM": return Color("d0bd99")
		"GUARD_ROOM": return Color("a3a184")
		"MINE_ROOM": return Color("c0a78c")
		"ROOT_HOLLOW": return Color("aa8757")
		"PANTRY_ROOM": return Color("c8aa70")
		"PROCESSING_ROOM": return Color("b69b84")
		"VENTILATION_ROOM": return Color("a8b5a3")
		"REFUSE_ROOM": return Color("9b8b6c")
		_: return Color("b7a383")

# Shared centre lines keep walking ants and the exposed excavation face inside
# the same curved cavities. Cached baked curves remain stable as digging grows.
const SURFACE_OPENING := Vector2(340, MapLayout.GROUND_Y)
static var _surface_path := PackedVector2Array()
static var _legacy_surface_path := PackedVector2Array()
static var _room_paths: Dictionary = {}

static func surface_tunnel() -> PackedVector2Array:
	if _surface_path.is_empty():
		_surface_path = _surface_curve(false)
	return _surface_path

static func legacy_surface_tunnel() -> PackedVector2Array:
	if _legacy_surface_path.is_empty():
		_legacy_surface_path = _surface_curve(true)
	return _legacy_surface_path

static func _surface_curve(legacy: bool) -> PackedVector2Array:
	var curve := Curve2D.new()
	curve.bake_interval = 5.0
	curve.add_point(Vector2(350, 391), Vector2.ZERO, Vector2(23, -12))
	curve.add_point(Vector2(387, 361), Vector2(0, 17), Vector2(0, -17))
	curve.add_point(Vector2(371, 313), Vector2(10, 15), Vector2(-10, -15))
	if legacy:
		# Active hauling saved the baked points of this route.
		curve.add_point(Vector2(340, 269), Vector2(9, 14), Vector2.ZERO)
	else:
		curve.add_point(Vector2(344, 289), Vector2(6, 9), Vector2(-4, -6))
		curve.add_point(SURFACE_OPENING, Vector2(0, 8), Vector2.ZERO)
	return curve.get_baked_points()

static func room_tunnel(center: Vector2) -> PackedVector2Array:
	var slot := MapLayout.slot_at_center(center)
	if slot >= 0:
		return MapLayout.segment_to_slot(slot)
	# Retain the general helper for old tools that preview an arbitrary point.
	if not _room_paths.has(center):
		var start := Vector2(clampf(center.x, 160, 320), 450)
		var delta := center - start
		var side := Vector2(-delta.y, delta.x).normalized()
		var curve := Curve2D.new()
		curve.bake_interval = 5.0
		curve.add_point(start, Vector2.ZERO, delta * 0.33 + side * 5)
		curve.add_point(center, -delta * 0.30 - side * 6, Vector2.ZERO)
		_room_paths[center] = curve.get_baked_points()
	return _room_paths[center]

static func access_path(slot: int) -> PackedVector2Array:
	return MapLayout.path_to_slot(slot)

static func point_along(path: PackedVector2Array, fraction: float) -> Vector2:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	var remaining := clampf(fraction, 0, 1) * length
	for i in range(1, path.size()):
		var segment := path[i - 1].distance_to(path[i])
		if remaining <= segment:
			return path[i - 1].lerp(path[i], remaining / maxf(segment, 0.001))
		remaining -= segment
	return path[-1] if not path.is_empty() else Vector2.ZERO

static func excavation_front(center: Vector2, progress: float, kind: String = "NURSERY_ROOM") -> Vector2:
	if progress <= 0.45:
		return point_along(room_tunnel(center), progress / 0.45)
	var growth := (progress - 0.45) / 0.55
	var edge := outline(kind, center, growth)
	var cursor := fposmod(growth * float(edge.size()), float(edge.size()))
	var index := int(cursor)
	return edge[index].lerp(edge[(index + 1) % edge.size()], cursor - index)

static func royal_outline(growth: float = 1.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 80:
		var angle := TAU * i / 80.0
		var edge := 0.97 + 0.07 * sin(angle * 3 + 0.4) + 0.045 * cos(angle * 5 - 0.2) + 0.018 * sin(angle * 7)
		points.append(Vector2(240, 420) + Vector2(cos(angle) * 108, sin(angle) * 50) * edge * growth)
	return points

static var _founding_path := PackedVector2Array()

static func founding_tunnel() -> PackedVector2Array:
	if _founding_path.is_empty():
		_founding_path = surface_tunnel().duplicate()
		_founding_path.reverse()
		var lower := Curve2D.new()
		lower.bake_interval = 5.0
		lower.add_point(Vector2(350, 391), Vector2.ZERO, Vector2(-25, 19))
		lower.add_point(Vector2(240, 420), Vector2(33, 0), Vector2.ZERO)
		var extension := lower.get_baked_points()
		extension.remove_at(0)
		_founding_path.append_array(extension)
	return _founding_path

# Rendering-only contour: the same chamber floor receives two-pixel cut-earth
# steps. Navigation and collision keep their exact original continuous shape.
# Three contours for each of 64 rooms plus the royal chamber fit together,
# avoiding eviction on every Overview frame after adding the inner-bank shade.
const PIXEL_EDGE_CACHE_LIMIT := 256
static var _pixel_edges: Dictionary = {}
static func pixel_edge(shape: PackedVector2Array) -> PackedVector2Array:
	if shape.size() < 3:
		return shape
	var key := hash(shape)
	if _pixel_edges.has(key):
		var cached: PackedVector2Array = _pixel_edges[key]
		_pixel_edges.erase(key)
		_pixel_edges[key] = cached
		return cached
	var low := shape[0].y
	var high := low
	for point in shape:
		low = minf(low,point.y)
		high = maxf(high,point.y)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var y := floorf(low/2.0)*2.0
	while y < high:
		var sample_y := clampf(y+1.0,low+0.001,high-0.001)
		var crossings: Array[float] = []
		for i in shape.size():
			var a := shape[i]
			var b := shape[(i+1)%shape.size()]
			if (a.y <= sample_y and b.y > sample_y) or (b.y <= sample_y and a.y > sample_y):
				crossings.append(lerpf(a.x,b.x,(sample_y-a.y)/(b.y-a.y)))
		if crossings.size() >= 2:
			crossings.sort()
			var x0 := floorf(crossings[0]/2.0)*2.0
			var x1 := ceilf(crossings[-1]/2.0)*2.0
			for point in [Vector2(x0,y),Vector2(x0,y+2)]:
				if left.is_empty() or left[-1] != point: left.append(point)
			for point in [Vector2(x1,y),Vector2(x1,y+2)]:
				if right.is_empty() or right[-1] != point: right.append(point)
		y += 2
	right.reverse()
	left.append_array(right)
	if left.size() < 3 or Geometry2D.triangulate_polygon(left).is_empty():
		left = shape
	if _pixel_edges.size() >= PIXEL_EDGE_CACHE_LIMIT:
		_pixel_edges.erase(_pixel_edges.keys()[0])
	_pixel_edges[key] = left
	return left
