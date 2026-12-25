extends SceneTree

const Ant = preload("res://scripts/pixel_ant.gd")
const Art = preload("res://scripts/nest_art.gd")
const Renderer = preload("res://scripts/nest_renderer.gd")

class Harness extends Control:
	var colony: Colony

func polygon_area(points: PackedVector2Array) -> float:
	var area := 0.0
	for i in points.size():
		area += points[i].cross(points[(i + 1) % points.size()])
	return absf(area) * 0.5

func _initialize() -> void:
	var kinds := ["worker", "nurse", "soldier", "digger", "carrier", "miner", "queen"]
	var sheet := Image.create(40 * (Ant.WALK_FRAMES + Ant.IDLE_FRAMES), 28 * kinds.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("b99a72"))
	var first_images: Array[PackedByteArray] = []
	for row in kinds.size():
		var frames: Array[Texture2D] = Ant.caste_frames(kinds[row])
		assert(frames.size() == Ant.WALK_FRAMES + Ant.IDLE_FRAMES)
		assert(frames[0] == Ant.caste_frames(kinds[row])[0], "Caste textures must be cached")
		for i in frames.size():
			var sprite := frames[i].get_image()
			assert(sprite.get_size() == Vector2i(40, 28))
			assert(not sprite.is_invisible(), "Every animation frame needs a complete ant")
			# Pixels remain clear of the cell edge, including soldiers' jaws.
			var used := sprite.get_used_rect()
			assert(used.position.x > 0 and used.position.y > 0)
			assert(used.end.x < 40 and used.end.y < 28)
			var crown_gold := Color("ffe298")
			assert((sprite.get_pixel(29, 7) == crown_gold) == (kinds[row] == "queen"), "Only the queen wears the crown in every frame")
			if kinds[row] == "queen":
				assert(sprite.get_pixel(27, 11) == crown_gold and sprite.get_pixel(31, 11) == crown_gold, "Crown band sits on the head")
			sheet.blend_rect(sprite, Rect2i(0, 0, 40, 28), Vector2i(i * 40, row * 28))
		assert(frames[0].get_image().get_data() != frames[1].get_image().get_data(), "Walking needs a stride cycle")
		assert(frames[Ant.WALK_FRAMES].get_image().get_data() != frames[Ant.WALK_FRAMES + 1].get_image().get_data(), "Resting ants still breathe")
		var body := frames[0].get_image().get_data()
		assert(not first_images.has(body), "Each caste must have its own visible silhouette or carapace")
		first_images.append(body)
	assert(Ant.frames()[0] == Ant.caste_frames("worker")[0])
	assert(Ant.frames(true)[0] == Ant.caste_frames("queen")[0])
	assert(Ant.caste_frames("unknown")[0] == Ant.frames()[0])
	assert(sheet.save_png("user://v07-castes.png") == OK)

	var center := Vector2(240, 700)
	var nursery := Art.outline("NURSERY_ROOM", center)
	var previous := PackedVector2Array()
	for kind in ["REARING_ROOM", "GUARD_ROOM", "MINE_ROOM"]:
		var points := Art.outline(kind, center)
		assert(points != nursery and points != previous)
		assert(points.size() >= 12 and polygon_area(points) > 3000)
		assert(not Geometry2D.triangulate_polygon(points).is_empty(), "Room shape must be a simple polygon")
		for point in points:
			assert(point.is_finite())
			assert(absf(point.x - center.x) <= 66 and absf(point.y - center.y) <= 32, "Room fits its mobile tap target")
		var smaller := Art.outline(kind, center, 0.4)
		assert(absf(polygon_area(smaller) / polygon_area(points) - 0.16) < 0.001)
		# Follow the expanding exposed face: exactly one contour lap gives
		# diggers time to walk its edge without flipping between far sides.
		var turn := 0.0
		var last_angle := 0.0
		for step in range(1, 401):
			var growth := step / 400.0
			var front := Art.excavation_front(center, 0.45 + growth * 0.55, kind)
			assert(front.is_finite())
			var angle := (front - center).angle()
			if step > 1:
				turn += wrapf(angle - last_angle, -PI, PI)
			last_angle = angle
		assert(absf(turn - TAU) < 0.15, "New rooms retain the single continuous excavation lap")
		previous = points
	assert(Art.tint("REARING_ROOM") != Art.tint("GUARD_ROOM"))
	# Long-lived colonies keep adding spoil after the old 3.6-volume cap.
	var early := Renderer.mound_profile(3.6)
	var grown := Renderer.mound_profile(30)
	var mature := Renderer.mound_profile(300)
	assert(grown.x > early.x and mature.x > grown.x)
	assert(grown.z > early.z and mature.z > grown.z)
	assert(mature.y + 351 < 410, "Surface food stays outside the right flank")
	for volume in [0.0, 0.3, 3.6, 30.0, 300.0]:
		var profile := Renderer.mound_profile(volume)
		assert(profile.is_finite())
		var shape := Renderer.mound_outline(331 - profile.x, 331, profile.z)
		assert(not Geometry2D.triangulate_polygon(shape).is_empty())
		assert(not Geometry2D.is_point_in_polygon(Vector2(341, 264), shape), "The founding entrance remains open")
	for kind in kinds:
		if kind != "queen":
			assert(Renderer.caste_scale(kind) * 10.0 <= 8.5, "Walking legs fit the common narrow tunnel floor")
	# Custom room IDs resolve their saved position rather than an old plot.
	var harness := Harness.new()
	harness.colony = Colony.new()
	harness.colony.rooms.append({"kind": "REARING_ROOM", "slot": 42, "x": 600.0, "y": 900.0, "progress": 1.0, "parent": -1, "path": [[280, 432], [420, 650], [600, 900]]})
	harness.colony.brood = [{"id": 1, "stage": 2, "caste": "carrier", "age": 0.0}]
	var renderer := Renderer.new()
	renderer.controller = harness
	assert(renderer.room_center(42) == Vector2(600, 900))
	assert(renderer.brood_position(0) == Vector2(629, 895))
	var route := renderer.room_draw_path(42)
	assert(route.size() == 3 and route[0] == MapLayout.HUB and route[-1] == Vector2(600, 900), "Custom access keeps its route without duplicate hub points")
	renderer.free()
	harness.free()
	print("PASS: seven cached caste animations, safe room shapes, one excavation lap, growing mound and dynamic room positions; atlas user://v07-castes.png")
	quit()
