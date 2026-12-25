class_name PixelAnt
extends RefCounted

const WALK_FRAMES := 12
const IDLE_FRAMES := 4
static var _frames_by_kind: Dictionary = {}
const ACTION_CATALOG := "res://assets/generated/provider_actions.json"
static var _action_catalog: Dictionary = {}
static var _action_catalog_read := false
static var _action_frames_by_key: Dictionary = {}
static var _action_resources: Dictionary = {}

# Imported action clips are optional during development. Their textures are
# sliced once and shared by every ant; the original gait sets remain intact.
static func _action_key(kind: String, action: String) -> String:
	return kind + "_" + action

static func _load_action(kind: String, action: String) -> void:
	var key := _action_key(kind,action)
	if _action_frames_by_key.has(key):
		return
	if not _action_catalog_read:
		_action_catalog_read = true
		if FileAccess.file_exists(ACTION_CATALOG):
			var data = JSON.parse_string(FileAccess.get_file_as_string(ACTION_CATALOG))
			if data is Dictionary:
				_action_catalog = data
	var frames_: Array[Texture2D] = []
	_action_frames_by_key[key] = frames_
	var info = _action_catalog.get(key)
	if not info is Dictionary or not info.has_all(["sheet","frame_width","frame_height","frame_count","fps","loop"]):
		return
	var path_ := str(info.sheet)
	var width_ := int(info.frame_width)
	var height_ := int(info.frame_height)
	var count := int(info.frame_count)
	if not path_.begins_with("res://assets/generated/") or width_ != 40 or height_ != 28 or count < 2 or count > 24 or float(info.fps) <= 0 or not ResourceLoader.exists(path_):
		return
	var sheet := load(path_) as Texture2D
	if sheet == null or sheet.get_size() != Vector2(width_*count,height_):
		return
	var animation := SpriteFrames.new()
	animation.add_animation(action)
	animation.set_animation_loop(action,bool(info.loop))
	animation.set_animation_speed(action,float(info.fps))
	for index in count:
		var texture := AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(index*width_,0,width_,height_)
		texture.filter_clip = true
		frames_.append(texture)
		animation.add_frame(action,texture)
	_action_resources[key] = animation

static func has_action(kind: String, action: String) -> bool:
	if action == "":
		return false
	_load_action(kind,action)
	return not _action_frames_by_key[_action_key(kind,action)].is_empty()

static func action_frames(kind: String, action: String) -> Array[Texture2D]:
	return _action_frames_by_key[_action_key(kind,action)] if has_action(kind,action) else caste_frames(kind)

static func action_resource(kind: String, action: String) -> SpriteFrames:
	return _action_resources.get(_action_key(kind,action)) if has_action(kind,action) else null

static func action_frame(kind: String, action: String, time: float, offset: float = 0) -> int:
	if not has_action(kind,action):
		return 0
	var info: Dictionary = _action_catalog[_action_key(kind,action)]
	return posmod(int(floor(time*float(info.fps)+offset)),int(info.frame_count))

# Original pixel sprites at 40 x 28. Alternating tripods follow a continuous
# stride cycle; the body stays steady instead of jumping between two poses.
static func line(image: Image, from: Vector2i, to: Vector2i, color: Color) -> void:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y))
	for i in steps + 1:
		var point := Vector2(from).lerp(Vector2(to), float(i) / maxi(steps, 1)).round()
		if point.x >= 0 and point.x < 40 and point.y >= 0 and point.y < 28:
			image.set_pixel(int(point.x), int(point.y), color)

static func oval(image: Image, center: Vector2i, radius: Vector2i, color: Color) -> void:
	for y in range(-radius.y, radius.y + 1):
		for x in range(-radius.x, radius.x + 1):
			if float(x * x) / (radius.x * radius.x) + float(y * y) / (radius.y * radius.y) <= 1:
				image.set_pixel(center.x + x, center.y + y, color)

static func frames(queen: bool = false) -> Array[Texture2D]:
	return caste_frames("queen" if queen else "worker")

# Texture sets are made once, including the set used in the caste cards. A
# colony may draw many ants without producing any images during a draw call.
static func caste_frames(kind: String) -> Array[Texture2D]:
	if kind not in ["worker", "nurse", "soldier", "digger", "carrier", "miner", "queen"]:
		kind = "worker"
	if not _frames_by_kind.has(kind):
		_frames_by_kind[kind] = _make_frames(kind)
	return _frames_by_kind[kind]

static func _make_frames(kind: String) -> Array[Texture2D]:
	var queen := kind == "queen"
	var nurse := kind == "nurse"
	var soldier := kind == "soldier"
	var digger := kind == "digger"
	var carrier := kind == "carrier"
	var miner := kind == "miner"
	var textures: Array[Texture2D] = []
	for frame in WALK_FRAMES + IDLE_FRAMES:
		var walking := frame < WALK_FRAMES
		var phase := TAU * (float(frame) / WALK_FRAMES if walking else float(frame - WALK_FRAMES) / IDLE_FRAMES)
		var image := Image.create(40, 28, false, Image.FORMAT_RGBA8)
		image.fill(Color.TRANSPARENT)
		var edge := Color("291b1c")
		var body := Color("884732") if queen else Color("713d2e")
		var light := Color("e4a95c") if queen else Color("d69559")
		var leg_joint := Color("8c5139")
		if nurse:
			body = Color("a16039")
			light = Color("f6c681")
		elif soldier:
			body = Color("653139")
			light = Color("dc8c71")
		elif digger:
			body = Color("804e2b")
			light = Color("ecad57")
		elif miner:
			body = Color("4c4a57")
			light = Color("a5b3b0")
		elif carrier:
			body = Color("795138")
			light = Color("e8b473")
		for side in [-1, 1]:
			for leg in 3:
				# Front/back legs on one side move with the middle leg opposite.
				var tripod := (leg + (1 if side > 0 else 0)) % 2
				var leg_phase := phase + tripod * PI
				var stride := sin(leg_phase) * 3.0 if walking else 0.0
				var lift := maxf(0.0, cos(leg_phase)) * 2.0 if walking else 0.0
				var anchor := 17 + leg * 4
				var joint := Vector2i(anchor + (leg - 1) * 2 + roundi(stride * 0.35), 14 + side * 6)
				var foot := Vector2i(anchor + (leg - 1) * 5 + roundi(stride), 14 + side * (10 - roundi(lift)))
				line(image, Vector2i(anchor, 14 + side * 2), joint, edge)
				line(image, joint, foot, edge)
				image.set_pixelv(joint, leg_joint)
		# Keep the silhouette stable. Breathing is a one-pixel highlight shift,
		# so nearby frames never flash or move the whole abdomen up and down.
		var breath := 1 if not walking and frame == WALK_FRAMES + 1 else 0
		oval(image, Vector2i(11, 14), Vector2i(9 if queen or carrier else (6 if nurse else (8 if soldier else 7)), 6 if queen or carrier else (4 if nurse else 5)), edge)
		oval(image, Vector2i(11, 13), Vector2i(7 if queen or carrier else (4 if nurse else (6 if soldier else 5)), 4 if queen or carrier else 3), body)
		line(image, Vector2i(8, 11 + breath), Vector2i(12, 10 + breath), light)
		line(image, Vector2i(13, 11), Vector2i(14, 14), body.darkened(0.35))
		oval(image, Vector2i(21, 14), Vector2i(5 if queen or soldier or digger or carrier or miner else 4, 3 if nurse else 4), edge)
		oval(image, Vector2i(21, 13), Vector2i(3, 2), Color("a06a46") if carrier else body)
		line(image, Vector2i(20, 12), Vector2i(22, 12), light)
		oval(image, Vector2i(29, 14), Vector2i(6 if soldier else (5 if digger or miner else 4), 5 if soldier or digger or miner else 4), edge)
		oval(image, Vector2i(29, 13), Vector2i(5 if soldier else (4 if digger or miner else 3), 3 if soldier or digger or miner else 2), body)
		line(image, Vector2i(27, 12), Vector2i(29, 11), light)
		for side in [-1, 1]:
			var feel: float = phase + side * 0.65
			var antenna_y := 6 + roundi(sin(feel) * (0.8 if walking else 1.3))
			var antenna_x := 34 + roundi(cos(feel) * 0.7)
			line(image, Vector2i(31, 14 + side), Vector2i(antenna_x, 14 + side * antenna_y), edge)
			line(image, Vector2i(antenna_x, 14 + side * antenna_y), Vector2i(37, 14 + side * (6 + roundi(sin(feel) * 0.7))), Color("60392c"))
			if soldier:
				# Broad paired jaws curve inward around the mouth, keeping their
				# full silhouette inside the same atlas cell as other castes.
				line(image, Vector2i(33, 14 + side * 2), Vector2i(37, 14 + side * 3), edge)
				line(image, Vector2i(37, 14 + side * 3), Vector2i(38, 14 + side), edge)
				image.set_pixel(35, 14 + side * 2, Color("d99473"))
			elif miner:
				# Heavy slate-coloured jaws chip stone with pale worn tips.
				line(image, Vector2i(32, 14 + side * 2), Vector2i(37, 14 + side * 4), edge)
				line(image, Vector2i(37, 14 + side * 4), Vector2i(38, 14 + side), edge)
				line(image, Vector2i(34, 14 + side * 2), Vector2i(37, 14 + side * 3), Color("bac5c7"))
			elif digger:
				# Short, broad soil-cutting jaws have pale worn inner edges.
				line(image, Vector2i(32, 14 + side * 2), Vector2i(36, 14 + side * 4), edge)
				line(image, Vector2i(36, 14 + side * 4), Vector2i(37, 14 + side * 2), edge)
				line(image, Vector2i(33, 14 + side * 2), Vector2i(35, 14 + side * 3), Color("e0a454"))
			else:
				line(image, Vector2i(32, 14 + side), Vector2i(35, 14 + side * 2), edge)
		# Glossy dark eyes and a warm reflected light on the cheek.
		oval(image, Vector2i(30, 13), Vector2i(2, 1), edge)
		image.set_pixel(30, 12, Color("ffe6ae"))
		image.set_pixel(29, 15, light)
		if queen:
			# Three gold points and a shaded band sit on the head in every pose.
			# Keep the crown inside the texture and clear of the moving antenna tips.
			var crown := ["...#...", "#..h..#", "#h#g#h#", "#ggggg#", ".#ggg#.", "#hhhhh#", ".#####."]
			var gold := {"#": Color("59351f"), "g": Color("e6ac39"), "h": Color("ffe298")}
			for y in crown.size():
				for x in crown[y].length():
					var pixel: String = crown[y][x]
					if gold.has(pixel):
						image.set_pixel(26 + x, 6 + y, gold[pixel])
			line(image, Vector2i(19, 11), Vector2i(23, 11), Color("f0b970"))
			line(image, Vector2i(6, 14), Vector2i(9, 17), Color("ab643e"))
			line(image, Vector2i(8, 12 + breath), Vector2i(11, 12 + breath), Color("f8c582"))
		elif nurse:
			line(image, Vector2i(8, 15), Vector2i(12, 16), Color("dc9d58"))
		elif soldier:
			line(image, Vector2i(27, 10), Vector2i(31, 10), Color("a45a53"))
		elif digger:
			line(image, Vector2i(27, 10), Vector2i(30, 10), Color("edaa55"))
		elif miner:
			line(image, Vector2i(27, 10), Vector2i(31, 10), Color("8d9ba2"))
			image.set_pixel(21, 12, Color("c1c8c7"))
		elif carrier:
			line(image, Vector2i(6, 15), Vector2i(12, 17), Color("ad794d"))
			image.set_pixel(22, 12, Color("ffd093"))
		textures.append(ImageTexture.create_from_image(image))
	return textures
