class_name TunnelArt
extends RefCounted

# Seeded cross-sections form an excavated cavity, rather than a stroked line.
# Only the excavation face changes while digging. Finished soil contours stay put.
static var _cache: Dictionary = {}
const CACHE_LIMIT := 128
const SAMPLE_STEP := 3.5
const WALL_COLOR := Color("c4a071")
const TUNNEL_WALL_COLOR := Color("977b56")
const FLOOR_COLOR := Color("ac8f68")
const OPENING_SHADE := Color("35281c")

static func draw(canvas: CanvasItem, path: PackedVector2Array, radius: float = 13.0, seed: int = 1, progress: float = 1.0) -> void:
	draw_outer(canvas, path, radius, seed, progress)
	draw_floor(canvas, path, radius, seed, progress)
	draw_details(canvas, path, radius, seed, progress)

# All connected cavities paint their banks first, and their floors second.
# Overlapping floors therefore open both sides of a doorway, with no chamber
# outline or change of floor colour painted across a traversable passage.
static func draw_outer(canvas: CanvasItem, path: PackedVector2Array, radius: float = 13.0, seed: int = 1, progress: float = 1.0) -> void:
	var visible := _visible_geometry(path, radius, seed, progress)
	if not visible.is_empty():
		_draw_strip(canvas, visible.outer, visible.samples.size(), visible.partial, TUNNEL_WALL_COLOR)

static func draw_floor(canvas: CanvasItem, path: PackedVector2Array, radius: float = 13.0, seed: int = 1, progress: float = 1.0) -> void:
	var visible := _visible_geometry(path, radius, seed, progress)
	if not visible.is_empty():
		# Indexed triangles remain valid where an inner bank doubles back at a
		# tight bend; a polygon triangulator would fold that bank.
		_draw_strip(canvas, visible.floor, visible.samples.size(), visible.partial, FLOOR_COLOR, path[0] == NestArt.SURFACE_OPENING)

static func draw_details(canvas: CanvasItem, path: PackedVector2Array, radius: float = 13.0, seed: int = 1, progress: float = 1.0, openings: Array = [], visible_rect: Rect2 = Rect2()) -> void:
	var visible := _visible_geometry(path, radius, seed, progress)
	if visible.is_empty():
		return
	var samples: Array = visible.samples
	var end: float = visible.end
	var floor_shape: PackedVector2Array = visible.floor
	var first_detail := 22.0 if path[0] == NestArt.SURFACE_OPENING else 6.0
	# Wall chips and severed roots belong only on exposed soil. Their old
	# positions inside a connecting chamber looked like a second door frame.
	for i in range(1, samples.size() - 1):
		var sample: Dictionary = samples[i]
		var d: float = sample.distance
		if d < first_detail or d > end - 9:
			continue
		var p: Vector2 = sample.point
		if visible_rect.has_area() and not visible_rect.has_point(p):
			continue
		var normal: Vector2 = sample.normal
		var index := int(d / SAMPLE_STEP)
		if (index + seed) % 4 == 0:
			var side := -1.0 if (index + seed) % 3 == 0 else 1.0
			var width: float = sample.left if side > 0 else sample.right
			var lip := (p + normal * side * (width - 1.8)).snapped(Vector2(2, 2))
			if not _inside_opening(lip, openings):
				canvas.draw_rect(Rect2(lip - Vector2.ONE, Vector2(2, 2)), Color("d6b783"))
		if (index + seed) % 7 == 0:
			var along_width := sin(index * 1.73 + seed) * radius * 0.35
			var grain := (p + normal * along_width).snapped(Vector2(2, 2))
			if Geometry2D.is_point_in_polygon(grain, floor_shape):
				canvas.draw_rect(Rect2(grain, Vector2(2, 2)), Color("967a53"))
		if (index + seed * 3) % 19 == 0:
			var root := (p + normal * (float(sample.left) - 1.0)).round()
			if not _inside_opening(root, openings):
				canvas.draw_line(root, (root - normal * 3).round(), Color("dbc08c"), 1, false)

static func _inside_opening(point: Vector2, openings: Array) -> bool:
	for opening in openings:
		if Geometry2D.is_point_in_polygon(point, opening):
			return true
	return false

static func floor_outline(path: PackedVector2Array, radius: float = 13.0, seed: int = 1, progress: float = 1.0) -> PackedVector2Array:
	var visible := _visible_geometry(path, radius, seed, progress)
	return visible.floor if not visible.is_empty() else PackedVector2Array()

static func _visible_geometry(path: PackedVector2Array, radius: float, seed: int, progress: float) -> Dictionary:
	if path.size() < 2 or progress <= 0.0 or radius <= 0.0:
		return {}
	var data := _geometry(path, radius, seed)
	# The three paint phases reuse one ribbon. Finished tunnels stay cached;
	# a live excavation replaces only its latest visible prefix.
	if data.get("visible_progress", -1.0) == progress:
		return data.visible
	var total: float = data.total
	if total < 0.05:
		return {}
	var end := total * clampf(progress, 0.0, 1.0)
	if end < 0.1:
		return {}
	var samples: Array = []
	for sample in data.samples:
		if sample.distance < end - 0.01:
			samples.append(sample)
		else:
			break
	samples.append(_section(path, end, total, radius, seed))
	if samples.size() < 2:
		return {}
	var partial := progress < 0.99999
	var outer := _ribbon(samples, end, partial, 0.0)
	var floor_shape := _ribbon(samples, end, partial, 2.7)
	if outer.size() < 3 or floor_shape.size() < 3:
		return {}
	var visible := {"samples": samples, "end": end, "partial": partial, "outer": outer, "floor": floor_shape}
	data.visible_progress = progress
	data.visible = visible
	return visible

static func _draw_strip(canvas: CanvasItem, polygon: PackedVector2Array, count: int, partial: bool, color: Color, shade_entrance: bool = false) -> void:
	var colors := PackedColorArray()
	for point in polygon:
		colors.append(OPENING_SHADE.lerp(color, smoothstep(0.0, 29.0, point.y - MapLayout.GROUND_Y)) if shade_entrance else color)
	var indices := PackedInt32Array()
	for i in count - 1:
		var low := polygon.size() - 1 - i
		var next_low := polygon.size() - 2 - i
		# Partial ribbons share one vertex at the closed excavation face.
		if partial and i == count - 2:
			next_low = count - 1
		indices.append_array(PackedInt32Array([i, low, i + 1]))
		if next_low != i + 1:
			indices.append_array(PackedInt32Array([low, next_low, i + 1]))
	var pixels := PackedVector2Array()
	for point in polygon:
		pixels.append((point/2.0).round()*2.0)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, pixels, colors)

static func _geometry(path: PackedVector2Array, radius: float, seed: int) -> Dictionary:
	var key := hash([path, radius, seed])
	if _cache.has(key):
		# Dictionary insertion order provides a small bounded LRU: visiting a
		# corridor refreshes it, rather than dropping every other cached floor.
		var cached: Dictionary = _cache[key]
		_cache.erase(key)
		_cache[key] = cached
		return cached
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	var samples: Array = []
	var distance := 0.0
	while distance < total:
		samples.append(_section(path, distance, total, radius, seed))
		distance += SAMPLE_STEP
	var data := {"total": total, "samples": samples}
	if _cache.size() >= CACHE_LIMIT:
		_cache.erase(_cache.keys()[0])
	_cache[key] = data
	return data

static func _position(path: PackedVector2Array, distance: float) -> Vector2:
	var left := maxf(0.0, distance)
	for i in range(1, path.size()):
		var length := path[i - 1].distance_to(path[i])
		if left <= length and length > 0.001:
			return path[i - 1].lerp(path[i], left / length)
		left -= length
	return path[-1]

static func _section(path: PackedVector2Array, distance: float, total: float, radius: float, seed: int) -> Dictionary:
	var point := _position(path, distance)
	if path[0] == NestArt.SURFACE_OPENING:
		radius *= lerpf(0.82, 1.0, smoothstep(0.0, 32.0, distance))
	var tangent := (_position(path, minf(total, distance + 4)) - _position(path, maxf(0.0, distance - 4))).normalized()
	if tangent.is_zero_approx():
		tangent = Vector2.DOWN
	var normal := Vector2(-tangent.y, tangent.x)
	var left := radius * (0.94 + 0.11 * sin(distance * 0.083 + seed * 1.93) + 0.065 * sin(distance * 0.43 + seed))
	var right := radius * (1.00 + 0.13 * sin(distance * 0.071 + seed * 2.17) + 0.075 * sin(distance * 0.38 + seed * 0.63))
	var previous := (point - _position(path, maxf(0.0, distance - 4))).normalized()
	var following := (_position(path, minf(total, distance + 4)) - point).normalized()
	if not previous.is_zero_approx() and not following.is_zero_approx():
		var turn := absf(previous.angle_to(following))
		var width_limit := maxf(radius * 0.55, 2.8 / maxf(turn, 0.001))
		left = minf(left, width_limit)
		right = minf(right, width_limit)
	return {"point": point, "normal": normal, "left": left, "right": right, "distance": distance}

static func _ribbon(samples: Array, end: float, partial: bool, inset: float) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for sample in samples:
		var point: Vector2 = sample.point
		var normal: Vector2 = sample.normal
		var left := maxf(0.3, float(sample.left) - inset)
		var right := maxf(0.3, float(sample.right) - inset)
		if partial:
			# Round only into already excavated ground, never ahead of the face.
			var cap := clampf((end - float(sample.distance)) / 8.0, 0, 1)
			var taper := sqrt(maxf(0.0, 1 - (1 - cap) * (1 - cap)))
			left *= taper
			right *= taper
		top.append(point + normal * left)
		bottom.append(point - normal * right)
	# A partial front is a single point, not two coincident polygon vertices.
	if partial and bottom.size() > 0:
		bottom.remove_at(bottom.size() - 1)
	bottom.reverse()
	top.append_array(bottom)
	return top
