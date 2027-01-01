class_name NestRenderer
extends Control

# Coordinates stay in map space; the parent clips the pannable map viewport.
var controller: Control
var colony: Colony:
	get: return controller.colony
var actor_motion: AntMotion:
	get: return controller.actor_motion
var font: Font:
	get: return controller.font
var worker_frames: Array[Texture2D]:
	get: return controller.worker_frames
var queen_frames: Array[Texture2D]:
	get: return controller.queen_frames
var ink: Color:
	get: return controller.world_ink
var muted: Color:
	get: return controller.world_muted
var selected_room: String:
	get: return controller.selected_room
var remove_mode: bool:
	get: return controller.remove_mode
var removal_slot: int:
	get: return controller.removal_slot
var have_previous: bool:
	get: return controller.have_previous
var previous_ready: bool:
	get: return controller.previous_ready
var previous_enemy_present: bool:
	get: return controller.previous_enemy_present
var previous_enemy: Vector2:
	get: return controller.previous_enemy
var _environment: EnvironmentLayer
var _lettering: Control
var _caption_layer: Control
var _pixel_filter: ColorRect
var _health_bar_at := Vector2.INF
var _hunter_coat := false
const WARNING_MARK := Color("b3472f")
const PIXEL_SHADER := preload("res://scripts/pixel_map.gdshader")
var _captions: Array[Dictionary] = []
# Kept as an instance switch for native pixel-equivalence checks. Culling
# changes which offscreen work is submitted, never the camera or geometry.
var culling_enabled := true
const CULL_MARGIN := 50.0
const PASSAGE_RADIUS := 7.75
const ENTRANCE_RADIUS := 9.5
const ROYAL_ART_SCALE := 1.12
const SOURCE_MARKER_X := 73
const QUEEN_SCALE := 1.18
const QUEEN_MOUTH_REACH := 19.0
const SPIDER_SCALE := 0.90
const HUNTER_SCALE := 1.3
const HAUL_BODY_SCALE := 0.70
const BROOD_SCALES := [0.74,0.86,0.88]
# One shared, fixed-size unit circle serves every ellipse. Dynamic centres and
# radii still build their own polygon, so this cache cannot grow with time.
static var _ellipse_unit := PackedVector2Array()
const CHAMBER_PROPS := preload("res://assets/generated/chamber_props.png")
const FORAGE_FOOD := preload("res://assets/generated/forage_food.png")
const FOOD_CELL := Vector2(16, 16)
const NEST_ENTRANCE := preload("res://assets/generated/pixel_engine_nest_entrance.png")
enum ChamberProp { BROOD, DRY_BED, SLAB, REST, POROUS, GRAVEL, ROOTS, CLAY, MYCELIUM }
const CATALOG_PROPS := {
	"NURSERY_ROOM": ChamberProp.BROOD, "PANTRY_ROOM": ChamberProp.DRY_BED,
	"LIVING_ROOM": ChamberProp.REST, "PROCESSING_ROOM": ChamberProp.SLAB,
	"VENTILATION_ROOM": ChamberProp.POROUS, "REFUSE_ROOM": ChamberProp.GRAVEL,
	"REARING_ROOM": ChamberProp.BROOD, "GUARD_ROOM": ChamberProp.ROOTS,
	"MINE_ROOM": ChamberProp.CLAY, "FUNGUS_FARM": ChamberProp.MYCELIUM,
}
const PRIORITY_MARKER_PATH := "res://assets/generated/pixel_engine_priority.png"
static var _priority_marker: Texture2D
static var _priority_marker_checked := false

static func priority_marker() -> Texture2D:
	if not _priority_marker_checked:
		_priority_marker_checked = true
		if ResourceLoader.exists(PRIORITY_MARKER_PATH):
			_priority_marker = load(PRIORITY_MARKER_PATH) as Texture2D
	return _priority_marker

static func actor_action(agent: Dictionary, pose: Dictionary) -> String:
	return "dig" if agent.get("caste","worker") == "worker" and agent.get("phase","") == "digging" and pose.get("working",false) and pose.get("dirt",false) else ""

static func surface_label_y(site: Dictionary) -> float:
	if int(site.id) == Colony.RAIN_SEED_SITE_ID:
		return 36.0
	return -48.0 if site.kind == "berry" else -13.0 if site.kind == "leaf" else -25.0

static func surface_caption_rect(site: Dictionary) -> Rect2:
	var center := Vector2(float(site.x),float(site.y))
	return Rect2(center+Vector2(-68,surface_label_y(site)-20),Vector2(150,28))

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_environment = EnvironmentLayer.new()
	_environment.show_behind_parent = true
	_environment.position = world_offset()
	_environment.scale = Vector2.ONE * view_zoom()
	add_child(_environment)
	var material_ := ShaderMaterial.new()
	material_.shader = PIXEL_SHADER
	material_.set_shader_parameter("palette_lut", PixelMap.lut())
	_pixel_filter = ColorRect.new()
	_pixel_filter.material = material_
	_pixel_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pixel_filter)
	_pixel_filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lettering = Control.new()
	_caption_layer = _lettering
	_lettering.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lettering.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_lettering.draw.connect(_draw_lettering)
	add_child(_lettering)
	_lettering.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func world_offset() -> Vector2:
	return Vector2(0, -MapLayout.WORLD_TOP - controller.map_scroll)

func view_zoom() -> float:
	return 1.0

func visible_fraction() -> float:
	return MapLayout.VIEW_HEIGHT / (MapLayout.WORLD_BOTTOM - MapLayout.WORLD_TOP)

func scroll_fraction() -> float:
	return controller.map_scroll / MapLayout.MAX_SCROLL

func world_to_view(point: Vector2) -> Vector2:
	return point * view_zoom() + world_offset()

func reset_world_transform() -> void:
	draw_set_transform(world_offset(), 0, Vector2.ONE * view_zoom())

func draw_actor_transform(point: Vector2, angle: float, scale_: float) -> void:
	draw_set_transform(world_to_view(point), angle, Vector2.ONE * scale_ * view_zoom())

func visual_time() -> float:
	return controller.visual_time()

func visual_founding_time() -> float:
	return controller.visual_founding_time()

func visual_room_progress(room: Dictionary) -> float:
	return controller.visual_room_progress(room)

func visual_alpha() -> float:
	return controller.visual_alpha()

func room_center(slot: int) -> Vector2:
	return colony.room_center(slot)

func visible_world_rect(margin: float = CULL_MARGIN) -> Rect2:
	var zoom_ := maxf(view_zoom(), 0.001)
	return Rect2(-world_offset() / zoom_, size / zoom_).grow(margin)

static func path_bounds(path: PackedVector2Array, padding: float = 0.0) -> Rect2:
	if path.is_empty():
		return Rect2()
	var bounds := Rect2(path[0], Vector2.ZERO)
	for point in path:
		bounds = bounds.expand(point)
	return bounds.grow(padding)

func room_in_view(center: Vector2, visible: Rect2) -> bool:
	return not culling_enabled or visible.intersects(Rect2(center - Vector2(75, 50), Vector2(150, 100)), true)

func path_in_view(path: PackedVector2Array, radius: float, visible: Rect2) -> bool:
	return not culling_enabled or (path.size() > 1 and visible.intersects(path_bounds(path, radius * 1.25 + 3), true))


static func _ellipse_points(center: Vector2, radius: Vector2) -> PackedVector2Array:
	if _ellipse_unit.is_empty():
		for i in 48:
			var angle := TAU * i / 48.0
			_ellipse_unit.append(Vector2(cos(angle), sin(angle)))
	var points := PackedVector2Array()
	points.resize(48)
	for i in 48:
		points[i] = center + _ellipse_unit[i] * radius
	return points

func ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	draw_colored_polygon(_ellipse_points(center, radius), color)

func ant(position_: Vector2, scale_: float, angle: float, queen: bool = false, walking: bool = false, offset: float = 0, cargo: bool = false, dirt: bool = false, gait: float = -1.0, cargo_kind: String = "plant", caste: String = "worker", cargo_style: String = "", action: String = "") -> void:
	var textures: Array[Texture2D] = queen_frames if queen else (worker_frames if caste == "worker" else PixelAnt.caste_frames(caste))
	if textures.is_empty():
		return
	var clock := visual_time()
	var walk_phase := gait / 2.3 if gait >= 0 else clock * 18 + offset
	var frame := int(walk_phase) % PixelAnt.WALK_FRAMES if walking else PixelAnt.WALK_FRAMES + int(clock * 3 + offset) % PixelAnt.IDLE_FRAMES
	if not queen and PixelAnt.has_action(caste,action):
		textures = PixelAnt.action_frames(caste,action)
		frame = PixelAnt.action_frame(caste,action,clock,offset)
	draw_actor_transform(position_, angle, scale_)
	draw_texture(textures[frame], Vector2(-20, -14))
	if cargo and cargo_kind != "soil":
		if cargo_kind == "protein":
			draw_colored_polygon(PackedVector2Array([Vector2(14, -3), Vector2(20, -5), Vector2(23, 0), Vector2(20, 4), Vector2(15, 3)]), Color("563a34"))
			draw_rect(Rect2(16, -2, 5, 4), Color("ba7f6a"))
			draw_line(Vector2(17, -1), Vector2(20, 2), Color("e5bd9c"), 1)
		elif cargo_kind == "clay":
			draw_colored_polygon(PackedVector2Array([Vector2(14, -3), Vector2(18, -5), Vector2(23, -2), Vector2(22, 3), Vector2(16, 4)]), Color("7d5540"))
			draw_colored_polygon(PackedVector2Array([Vector2(15, -2), Vector2(18, -3), Vector2(21, -1), Vector2(20, 2), Vector2(16, 2)]), Color("b38c66"))
			draw_line(Vector2(17, -2), Vector2(20, -1), Color("d1b18a"), 1)
		else:
			draw_plant_piece(Vector2(20, -1), maxi(0, Colony.PLANT_FOOD_KINDS.find(cargo_style)), 0.84)
	if (cargo and cargo_kind == "soil") or (dirt and not cargo):
		draw_rect(Rect2(14, -4, 8, 7), Color("563a29"))
		draw_rect(Rect2(15, -3, 6, 5), Color("bc8b52"))
		draw_rect(Rect2(16, -3, 2, 2), Color("e0ba78"))
	reset_world_transform()

static func caste_scale(caste: String) -> float:
	match caste:
		"soldier": return 0.56
		"nurse": return 0.48
		"digger": return 0.55
		"miner": return 0.58
		"carrier": return 0.57
		_: return 0.50

func _draw() -> void:
	if controller == null:
		return
	_captions.clear()
	_health_bar_at = Vector2.INF
	reset_world_transform()
	_environment.position = world_offset()
	_environment.scale = Vector2.ONE * view_zoom()
	draw_mound()
	draw_damp_soil()
	draw_cavities()
	draw_surface_opening()
	draw_resource_patches()
	draw_royal_chamber()
	draw_rooms()
	draw_connections()
	draw_build_choices()
	draw_stocks()
	for i in colony.brood.size():
		draw_brood(colony.brood[i], brood_position(i))
	draw_queen()
	draw_carcass_haul()
	for agent in colony.agents:
		var id := int(agent.id)
		if not actor_motion.poses.has(id):
			continue
		var pose: Dictionary = actor_motion.poses[id]
		var fighting: bool = pose.get("fighting", false)
		var processing: bool = pose.get("processing", false)
		var cleaning: bool = pose.get("cleaning", false)
		var nursing: bool = pose.get("nursing", false)
		var tending: bool = pose.get("tending_stock", false)
		var mining: bool = pose.get("mining", false)
		var farming: bool = pose.get("farming",false)
		var pulling: bool = pose.get("hauling",false) and agent.phase == "haul_return" and colony.carcass_haul.get("phase","") == "moving"
		var attack := float(pose.get("attack_phase", 1.0))
		var lunge := sin(clampf(attack / 0.35, 0, 1) * PI) * 0.8 if fighting and attack < 0.35 else 0.0
		var direction := Vector2(cos(pose.angle), sin(pose.angle))
		var position_: Vector2 = pose.get("render_position", pose.position) + direction * lunge
		var caste: String = agent.get("caste", "worker")
		ant(position_, caste_scale(caste), pose.angle, false, pose.walking or pose.get("turning", false) or pose.working or fighting or processing or cleaning or tending or mining or farming or pulling, id * 1.7, pose.cargo, pose.dirt, pose.gait if pose.walking else -1.0, pose.get("cargo_kind", "plant"), caste,pose.get("cargo_style",""),actor_action(agent,pose))
		if pulling:
			# Feet keep bracing while the heavier shared load advances slowly.
			var press := fposmod(visual_time()*2.0+id*0.31,1.0)
			var foot := position_-direction*5+Vector2(0,sin(press*TAU)*1.5)
			draw_rect(Rect2(foot,Vector2(1,1)),Color("d2b07b",0.25*(1-press)))
		if fighting and attack < 0.12:
			var hit := position_ + direction * 10
			draw_line(hit - Vector2(3, 2), hit + Vector2(3, 2), Color("f0d8a5"), 1.3, true)
			draw_line(hit + Vector2(-2, 3), hit + Vector2(2, -3), Color("f0d8a5"), 1.3, true)
		elif processing:
			var chip := position_ + direction * 10
			draw_circle(chip + Vector2(0, -sin(visual_time() * 9 + id) * 1.5), 1.2, Color("b97860"))
		elif mining:
			var pulse := fposmod(visual_time() * 1.5 + id * 0.19, 1.0)
			var chip := position_ + direction * (9 + pulse * 4) + Vector2(0, -sin(pulse * PI) * 2)
			draw_circle(chip, 1.0, Color("c5a377", 1 - pulse))
		if nursing:
			# A pale food droplet is passed at the mouth while antennae tend brood.
			var pulse := fposmod(visual_time() * 0.8 + id * 0.17, 1.0)
			if pulse < 0.65:
				var mouth := position_ + direction * (9.0 + sin(pulse * PI) * 0.8)
				ellipse(mouth, Vector2(1.4, 0.8), Color("e1d4aa", 0.9))
		elif cleaning:
			var flick := fposmod(visual_time() * 1.2 + id * 0.23, 1.0)
			var speck := position_ + direction * 10 + Vector2(0, -sin(flick * PI) * 3)
			draw_rect(Rect2(speck, Vector2(1.4, 1.4)), Color("927a51", 1 - flick))
		elif farming:
			var drop := position_ + direction * 9 + Vector2(0,-sin(visual_time()*3+id)*1.5)
			ellipse(drop,Vector2(1.8,1),Color("d9d9a6"))
		elif tending:
			var seed := position_ + direction * 10
			ellipse(seed, Vector2(2, 1.1), Color("bcad72"))
	draw_weather()
	draw_surface_sites()
	draw_visitors()
	# Hints stay attached to the viewport while the world moves underneath.
	draw_set_transform(Vector2.ZERO)
	var hint_size := 17 if controller.interface_preferences.large_text else 14
	var hint_width := minf(font.get_string_size(tr("MAP_DRAG"), HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x + 16.0, 235.0)
	var hint := Rect2(6, 4, hint_width, hint_size + 11)
	if caption_space_free(hint):
		_captions.append({"position": Vector2(14, hint_size + 7), "text": tr("MAP_DRAG"), "size": hint_size, "plate": hint})
	if _pixel_filter != null:
		_pixel_filter.material.set_shader_parameter("grid_phase", world_offset().posmod(1.0))
		_pixel_filter.material.set_shader_parameter("map_size", size)
	_lettering.queue_redraw()
	draw_line(Vector2(475, 8), Vector2(475, 391), Color("251e18", 0.35), 3)
	var thumb := clampf(visible_fraction(), 0, 1) * 383.0
	var thumb_top: float = 8 + clampf(scroll_fraction(), 0, 1) * (383.0 - thumb)
	draw_line(Vector2(475, thumb_top), Vector2(475, thumb_top + thumb), Color("d2c094", 0.7), 3)
	reset_world_transform()

static var _hint_style: StyleBoxFlat
static func _map_hint_style() -> StyleBoxFlat:
	if _hint_style == null:
		_hint_style = StyleBoxFlat.new()
		_hint_style.bg_color = Color("143c35", 0.92)
		_hint_style.set_corner_radius_all(7)
	return _hint_style

func _draw_lettering() -> void:
	if _health_bar_at.is_finite():
		var point := world_to_view(_health_bar_at)
		_lettering.draw_rect(Rect2(point + Vector2(-19, -29), Vector2(38, 4)), Color("443b2b"))
		_lettering.draw_rect(Rect2(point + Vector2(-18, -28), Vector2(36 * colony.enemy_health / colony.enemy_max_health(), 2)), Color("d0a573"))
	for caption in _captions:
		_lettering.draw_style_box(_map_hint_style(), caption.plate)
		_lettering.draw_string(font, caption.position, caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.size, NestUIArt.CREAM)

func caption_space_free(plate: Rect2) -> bool:
	for existing in _captions:
		if plate.grow(3).intersects(existing.plate):
			return false
	return true

func source_caption_at(point: Vector2) -> int:
	var tap := world_to_view(point)
	for caption in _captions:
		if caption.has("source") and caption.plate.has_point(tap):
			return caption.source
	return -1

func draw_map_caption(anchor: Vector2, text: String, size_: int, max_width: float = 130, source: int = -1) -> void:
	# Zoom the world anchor only. Drawing glyphs at screen resolution keeps
	# labels crisp at 3× and readable in the starting overview.
	var point := world_to_view(anchor)
	if point.x < 0 or point.x > size.x or point.y < size_ or point.y > size.y + 3:
		return
	max_width *= minf(1.0, view_zoom())
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x)
	if width > max_width:
		size_ = maxi(13, floori(size_ * max_width / width))
		width = ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x)
	var baseline := Vector2(clampf(point.x - width * 0.5, 9, size.x - width - 11), clampf(point.y, size_ + 4, size.y - 7)).round()
	var plate := Rect2(baseline - Vector2(6, size_ + 2), Vector2(width + 12, size_ + 7))
	if caption_space_free(plate):
		_captions.append({"position": baseline, "text": text, "size": size_, "plate": plate, "source": source})

# Inspector and drawing share exact brood locations, including multiple nurseries.
func brood_position(index: int) -> Vector2:
	var nurseries: Array[int] = []
	for room in colony.rooms:
		if room.kind in ["NURSERY_ROOM", "REARING_ROOM"] and room.progress >= 1.0 and not room.get("removing", false):
			nurseries.append(int(room.slot))
	var count := maxi(nurseries.size(), 1)
	var nursery := index % count
	var stage := int(colony.brood[index].stage)
	var local_index := 0
	var group_size := 0
	for other in colony.brood.size():
		if other % count == nursery and int(colony.brood[other].stage) == stage:
			group_size += 1
			if other < index:
				local_index += 1
	var center := Vector2(277, 434)
	if not nurseries.is_empty():
		center = room_center(nurseries[nursery]) + Vector2(-29 + stage * 29, 8 if stage == 1 else -5)
	else:
		center += Vector2((stage - 1) * 16, 0)
	# Each stage occupies its own fibre bed; high brood counts grow a small heap.
	var column := local_index % 4
	var row := local_index / 4
	var spread := Vector2((column - (mini(group_size, 4) - 1) * 0.5) * 6.5, (row % 3) * 5.0)
	return center + spread

func draw_brood(item: Dictionary, position_: Vector2) -> void:
	var id := int(item.get("id", 0))
	var stage := int(item.stage)
	# Keep the life stages legible while leaving space between eggs and nurses.
	draw_actor_transform(position_,0,float(BROOD_SCALES[stage]))
	position_ = Vector2.ZERO
	var caste: String = item.get("caste", "worker")
	var breathing := sin(visual_time() * 1.8 + id * 1.7) * 0.25
	ellipse(position_ + Vector2(0, 1.8), Vector2(4.0 if stage == 0 else 6, 2.2), Color("65503a", 0.24))
	match stage:
		0:
			ellipse(position_, Vector2(2.8, 3.8), Color("b5a57c"))
			ellipse(position_ + Vector2(-0.2, -0.4), Vector2(2.3, 3.2), Color("f3ebc9"))
			draw_line(position_ + Vector2(-0.8, -2.2), position_ + Vector2(-0.8, -0.5), Color("fff8df"), 1, true)
			draw_circle(position_ + Vector2(0.6, 1.7), 0.6, Color("d8c99d"))
		1:
			# Five soft segments curl towards a darker mouth capsule.
			for segment in range(4, -1, -1):
				var body := position_ + Vector2(-3.8 + segment * 1.7, sin(segment * 0.8) * 1.4 + breathing)
				ellipse(body + Vector2(0, 0.7), Vector2(2.1, 2.9), Color("b9a77f"))
				ellipse(body, Vector2(1.8, 2.5), Color("f0dfaf").darkened(segment * 0.025))
				draw_line(body + Vector2(-0.5, -1.7), body + Vector2(0.3, -1.9), Color("fff2cc"), 0.8, true)
			var head := position_ + Vector2(-4.4, -0.2 + breathing)
			draw_circle(head, 1.6, Color("d2bb8e"))
			draw_circle(head + Vector2(-0.8, 0.7), 0.7, Color("79593c"))
		2:
			ellipse(position_, Vector2(5.5, 3.4), Color("88613e"))
			ellipse(position_ + Vector2(0, -0.5), Vector2(5.0, 2.8), Color("c9a16b"))
			for segment in 4:
				var x := -2.6 + segment * 1.8
				draw_line(position_ + Vector2(x, -2.1), position_ + Vector2(x - 0.6, 1.7), Color("a47c50", 0.8), 0.8, true)
			draw_line(position_ + Vector2(-3.2, -1.2), position_ + Vector2(2.0, -1.8), Color("e3c692"), 0.8, true)
			draw_circle(position_ + Vector2(3.0, 0), 1.2, Color("9d774e", 0.7))
	# A slight shell tint becomes an amber nurse band or broad soldier head
	# shadow as the cocoon matures. Brood remains biological, without badges.
	if caste != "worker":
		var accent := Color("9b895c", 0.8) if caste == "nurse" else Color("696a53", 0.85)
		if caste == "digger":
			accent = Color("ac8b51", 0.85)
		elif caste == "miner":
			accent = Color("9aa7ad",0.85)
		elif caste == "carrier":
			accent = Color("9a7552", 0.8)
		match stage:
			0:
				draw_line(position_ + Vector2(-1.4, 2), position_ + Vector2(1.1, 2.4), Color(accent, 0.5), 0.8, true)
			1:
				ellipse(position_ + Vector2(-4.3, 0.1 + breathing), Vector2(1.5 if caste == "nurse" else 2.0, 1.1), accent)
			2:
				if caste == "nurse":
					draw_line(position_ + Vector2(-0.8, -2.0), position_ + Vector2(-1.5, 1.9), accent, 1.1, true)
				elif caste == "carrier":
					ellipse(position_ + Vector2(-2.0, 0.1), Vector2(2.2, 1.6), accent)
				else:
					ellipse(position_ + Vector2(2.6, -0.1), Vector2(2.0, 1.7), accent)
	reset_world_transform()

func _stock_shares(kind: String, amount: float) -> Dictionary:
	var slots: Array[int] = []
	for room in colony.rooms:
		if room.kind == kind and room.progress >= 1 and not Colony.is_removing(room):
			slots.append(int(room.slot))
	if slots.is_empty():
		return {-1: maxf(0, amount)}
	slots.sort()
	var shares := {}
	for slot in slots:
		shares[slot] = maxf(0, amount) / slots.size()
	return shares

func draw_stocks() -> void:
	if not colony.chamber_ready:
		return
	# Inventory is pooled by the simulation. Show equal visual shares at every
	# eligible site, without inventing per-room stock or multiplying icon cost.
	var plant_stock := colony.plant_food_stocks()
	var pantries := _stock_shares("PANTRY_ROOM", 0.0)
	var heap_budget := maxi(1, 10 / pantries.size())
	for slot in pantries:
		var pantry := int(slot) >= 0
		var center := room_center(int(slot)) + Vector2(0, 4) if pantry else Vector2(183, 441)
		var spacing := 24.0 if pantry else 17.0
		for kind_index in Colony.PLANT_FOOD_KINDS.size():
			var amount := float(plant_stock.get(Colony.PLANT_FOOD_KINDS[kind_index], 0.0)) / pantries.size()
			draw_plant_heap(center + Vector2((kind_index - 1.5) * spacing, 0), kind_index, amount, heap_budget)
	var raw := _stock_shares("PROCESSING_ROOM", colony.raw_protein)
	var raw_budget := maxi(1, 22 / raw.size())
	for slot in raw:
		var center := room_center(int(slot)) + Vector2(-31, 7) if int(slot) >= 0 else Vector2(172, 414)
		draw_protein_heap(center, raw[slot], false, int(slot), raw_budget)
	var processors := _stock_shares("PROCESSING_ROOM", colony.protein_food)
	if not processors.has(-1):
		var protein_budget := maxi(1, 22 / processors.size())
		for slot in processors:
			draw_protein_heap(room_center(int(slot)) + Vector2(30, 7), processors[slot], true, int(slot), protein_budget)
	elif colony.protein_food > 0:
		var prepared := _stock_shares("PANTRY_ROOM", colony.protein_food)
		var protein_budget := maxi(1, 16 / prepared.size())
		for slot in prepared:
			var origin := room_center(int(slot)) + Vector2(0, 15) if int(slot) >= 0 else Vector2(198, 452)
			draw_protein_heap(origin, prepared[slot], true, int(slot), protein_budget)
	var refuse := _stock_shares("REFUSE_ROOM", colony.waste)
	var waste_budget := maxi(1, 24 / refuse.size())
	for slot in refuse:
		var center := room_center(int(slot)) if int(slot) >= 0 else Vector2(314, 444)
		for i in mini(int(ceil(float(refuse[slot]) * 3)), waste_budget):
			var piece := center + Vector2(-24 + fmod(i * 17.7, 51), 7 - fmod(i * 7.9, 13)) * (1.0 if int(slot) >= 0 else 0.35)
			draw_rect(Rect2(piece, Vector2(3 + i % 3, 2)), Color("786650") if i % 2 else Color("b39b76"))
	var clay_sites := _stock_shares("MINE_ROOM", colony.clay_stock)
	var clay_budget := maxi(1, 28 / clay_sites.size())
	for slot in clay_sites:
		var origin := room_center(int(slot)) + Vector2(-30, 8) if int(slot) >= 0 else Vector2(157, 430)
		for j in mini(int(ceil(float(clay_sites[slot]))), clay_budget):
			var piece := origin + Vector2(sin(j * 2.399) * maxf(3, 12 - j / 7.0), 2 - j / 6.0 * 2 + sin(j * 1.7))
			draw_clay_piece(piece, 2.1 + j % 3 * 0.3)

func draw_clay_piece(point: Vector2, radius: float, alpha: float = 1.0) -> void:
	var center := point.round()
	var spread := roundi(radius)
	draw_rect(Rect2(center - Vector2(spread, 0), Vector2(spread * 2, 2)), Color("876c52", alpha))
	draw_rect(Rect2(center - Vector2(spread - 1, spread - 1), Vector2(spread * 2 - 2, spread)), Color("a88c6a", alpha))
	draw_rect(Rect2(center - Vector2(spread - 1, spread - 1), Vector2(spread - 1, 1)), Color("ccb992", alpha))

func draw_resource_patches() -> void:
	var visible := visible_world_rect()
	var hollow: Vector2 = Colony.ROOT_HOLLOW_CENTER
	if room_in_view(hollow, visible) and colony.root_hollow_hint_visible():
		var crack := PackedVector2Array([hollow + Vector2(-14, 2), hollow + Vector2(-8, -3), hollow + Vector2(-2, -3), hollow + Vector2(2, 2), hollow + Vector2(9, 2), hollow + Vector2(14, -2)])
		draw_polyline(crack, Color("51371f"), 4, false)
		draw_polyline(crack, Color("aa8757"), 1, false)
		draw_line(crack[3], hollow + Vector2(1, 7), Color("51371f"), 2, false)
		if view_zoom() >= 0.7:
			var caption_size := 17 if controller.interface_preferences.large_text else 15
			draw_map_caption(hollow + Vector2(-24, 27), tr("ROOT_HOLLOW_HINT"), caption_size)
	for patch in colony.resource_patches:
		var point := Vector2(float(patch.x), float(patch.y))
		var discovered: bool = patch.get("discovered", false)
		var remaining := maxf(0, float(patch.remaining))
		if int(patch.id) == Colony.ROOT_SEED_CACHE_ID:
			if discovered and room_in_view(point, visible):
				draw_plant_heap(point, Colony.PLANT_FOOD_KINDS.find("seed"), remaining, 9)
			continue
		var clay: bool = patch.kind == "clay"
		if not discovered:
			# An unexposed clay seam is a quiet geological trace. Food caches
			# have no visible marker until the colony reaches their soil layer.
			if clay:
				for j in 3:
					var seam := point + Vector2(-8 + j * 7, sin(j * 2.0 + float(patch.id)) * 3)
					draw_clay_piece(seam, 3 + j % 2, 0.28)
			continue
		ellipse(point + Vector2(0, 2), Vector2(17, 7), Color("5e4935", 0.35))
		if clay:
			for j in mini(int(ceil(remaining)), 14):
				var shard := point + Vector2(sin(j * 2.399 + float(patch.id)) * 13, cos(j * 2.399) * 5)
				draw_clay_piece(shard, 2.6 + j % 3 * 0.6)
			if remaining <= 0:
				draw_line(point + Vector2(-9, 1), point + Vector2(8, -1), Color("8d755b", 0.6), 1, true)
		else:
			# Buried insect remains use shell/rib shapes, never leaf pixels.
			for j in mini(int(ceil(remaining)), 12):
				var shell := point + Vector2(sin(j * 2.399 + float(patch.id)) * 12, cos(j * 1.7) * 4)
				draw_protein_piece(shell.round(), false, j)
			if remaining <= 0:
				draw_polyline(PackedVector2Array([point + Vector2(-9, 2), point + Vector2(-3, -1), point + Vector2(4, 1), point + Vector2(10, -1)]), Color("725e49", 0.7), 1, true)

func draw_protein_heap(center: Vector2, amount: float, processed: bool, variation: int, budget: int) -> void:
	for i in mini(int(ceil(amount)), budget):
		var layer := i / 5
		var piece := center + Vector2((i % 5 - 2) * (4.5 if processed else 5.0) + sin(i * 1.8), -layer * 3.0)
		draw_protein_piece(piece, processed, i + variation)

func draw_plant_piece(center: Vector2, kind_index: int, scale_: float) -> void:
	var source := Rect2(Vector2(kind_index % 2, kind_index / 2) * FOOD_CELL, FOOD_CELL)
	var size_ := FOOD_CELL * scale_
	draw_texture_rect_region(FORAGE_FOOD, Rect2(center - size_ * 0.5, size_), source)

func draw_plant_heap(center: Vector2, kind_index: int, amount: float, budget: int) -> void:
	var count := mini(ceili(amount), budget)
	if count <= 0:
		return
	ellipse(center + Vector2(0, 3), Vector2(7, 2.5), Color("775f3e", 0.24))
	for i in range(count - 1, -1, -1):
		var piece := center + Vector2(sin(i * 2.4) * 5, -sqrt(i) * 2.4)
		draw_plant_piece(piece, kind_index, 0.54)

func draw_protein_piece(position_: Vector2, processed: bool, variation: int) -> void:
	var points := PackedVector2Array([position_ + Vector2(-2, -2), position_ + Vector2(2, -3), position_ + Vector2(4, 0), position_ + Vector2(1, 2), position_ + Vector2(-3, 1)])
	draw_colored_polygon(points, Color("92614e") if not processed else Color("c99a78"))
	draw_line(position_ + Vector2(-1, -1), position_ + Vector2(2, 0), Color("dfb591") if not processed else Color("efcea3"), 1)
	if not processed and variation % 2 == 0:
		draw_line(position_ + Vector2(-2, 1), position_ + Vector2(3, 1), Color("594134"), 1)

func room_draw_path(slot: int) -> PackedVector2Array:
	var path := colony.room_segment(slot).duplicate()
	var room := colony.room_at(slot)
	if not room.is_empty() and colony.room_parent(room) == -1 and (path.is_empty() or not path[0].is_equal_approx(MapLayout.HUB)):
		# The narrower royal room no longer hides the whole hub-to-branch leg.
		# Draw the same short connection which walking workers actually use.
		path.insert(0, MapLayout.HUB)
	return path

func room_draw_progress(slot: int, progress: float) -> float:
	var fraction := minf(progress / 0.45, 1.0)
	if not colony.chamber_ready:
		return fraction
	var room := colony.room_at(slot)
	if room.is_empty() or colony.room_parent(room) != -1:
		return fraction
	var segment := colony.room_segment(slot)
	var prefix := MapLayout.HUB.distance_to(segment[0])
	var length := 0.0
	for i in range(1, segment.size()):
		length += segment[i - 1].distance_to(segment[i])
	return (prefix + length * fraction) / maxf(prefix + length, 0.001)

func draw_cavities() -> void:
	var visible := visible_world_rect()
	var tunnels: Array[Dictionary] = []
	var chambers: Array[Dictionary] = []
	var openings: Array = []
	var tunnel_progress := colony.founding_tunnel_progress(visual_founding_time()) if not colony.chamber_ready else 1.0
	var royal_growth := colony.founding_chamber_progress(visual_founding_time()) if not colony.chamber_ready else 1.0
	if tunnel_progress > 0:
		var path := NestArt.founding_tunnel()
		# The queen needs the original clearance while she digs the entrance.
		var radius := lerpf(12.0, ENTRANCE_RADIUS, royal_growth)
		if path_in_view(path, radius, visible):
			tunnels.append({"path": path, "radius": radius, "seed": 17, "progress": tunnel_progress})
	var royal_bounds := Rect2(MapLayout.ROYAL_CENTER - MapLayout.ROYAL_ENVELOPE, MapLayout.ROYAL_ENVELOPE * 2.0)
	if royal_growth > 0.002 and (not culling_enabled or visible.intersects(royal_bounds, true)):
		var scale_ := royal_growth * ROYAL_ART_SCALE
		chambers.append({"outer": NestArt.royal_outline(scale_), "floor": NestArt.royal_outline(scale_ * 0.95)})
	for room in colony.rooms:
		var progress := visual_room_progress(room)
		var center := room_center(int(room.slot))
		if progress > 0 or (colony.chamber_ready and colony.room_parent(room) == -1):
			var path := room_draw_path(int(room.slot))
			if path_in_view(path, PASSAGE_RADIUS, visible):
				tunnels.append({"path": path, "radius": PASSAGE_RADIUS, "seed": 31 + int(room.slot) * 7, "progress": room_draw_progress(int(room.slot), progress)})
		if progress > 0.45 and room_in_view(center, visible):
			var growth := (progress - 0.45) / 0.55
			var tint := Color("bc8f76") if room.get("removing", false) else NestArt.tint(room.kind)
			chambers.append({"outer": NestArt.outline(room.kind, center, growth), "floor": NestArt.outline(room.kind, center + Vector2(0, 1), growth * 0.92), "center": center, "kind": room.kind, "growth": growth, "tint": tint})
	for connection in colony.connections:
		var progress: float = controller.visual_connection_progress(connection)
		if progress > 0:
			var path := colony.connection_path(int(connection.a), int(connection.b))
			if path_in_view(path, PASSAGE_RADIUS, visible):
				tunnels.append({"path": path, "radius": PASSAGE_RADIUS, "seed": 200 + int(connection.a) * 9 + int(connection.b), "progress": progress})
	# This is the visual union of the excavated silhouettes: every bank is
	# beneath every floor. A chamber rim can never cross a connecting tunnel.
	# Two simple paint passes avoid costly polygon booleans on a phone.
	for chamber in chambers:
		draw_colored_polygon(NestArt.pixel_edge(chamber.outer), TunnelArt.WALL_COLOR)
		openings.append(chamber.outer)
	for tunnel in tunnels:
		TunnelArt.draw_outer(self, tunnel.path, tunnel.radius, tunnel.seed, tunnel.progress)
	for chamber in chambers:
		# A stepped inner bank gives the excavated earth depth. Tunnel floors
		# are painted afterward, so this shadow never closes a real doorway.
		draw_colored_polygon(NestArt.pixel_edge(chamber.floor), Color("8f5135"))
		var center: Vector2 = chamber.get("center", Vector2(240, 420))
		var inset := PackedVector2Array()
		for point in chamber.floor:
			inset.append(center + (point - center) * 0.94)
		draw_colored_polygon(NestArt.pixel_edge(inset), TunnelArt.FLOOR_COLOR)
	for tunnel in tunnels:
		TunnelArt.draw_floor(self, tunnel.path, tunnel.radius, tunnel.seed, tunnel.progress)
	# Material changes fade inside each room, instead of cutting across its
	# entrance. Its silhouette, furnishings and grains keep its own identity.
	for chamber in chambers:
		if chamber.has("tint"):
			draw_cavity_tint(chamber.center, NestArt.outline(chamber.kind, chamber.center, float(chamber.growth) * 0.88), chamber.tint)
	for tunnel in tunnels:
		TunnelArt.draw_details(self, tunnel.path, tunnel.radius, tunnel.seed, tunnel.progress, openings, visible if culling_enabled else Rect2())

func draw_cavity_tint(center: Vector2, edge: PackedVector2Array, tint: Color) -> void:
	var points := PackedVector2Array([center])
	points.append_array(edge)
	var colors := PackedColorArray([Color(tint, 0.76)])
	var indices := PackedInt32Array()
	for i in edge.size():
		colors.append(Color(tint, 0.0))
		indices.append_array(PackedInt32Array([0, i + 1, (i + 1) % edge.size() + 1]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)

func draw_rooms() -> void:
	var visible := visible_world_rect()
	for room in colony.rooms:
		var slot := int(room.slot)
		var center := room_center(slot)
		var progress := visual_room_progress(room)
		# A handful of buried survey marks show the unexcavated plan without
		# drawing a line through the finished cavity. Its route can cross the
		# viewport even when the future chamber lies outside it.
		if progress < 0.45:
			var route := room_draw_path(slot)
			if path_in_view(route, 3, visible):
				draw_room_plan_marks(route, room_draw_progress(slot, progress))
		if not room_in_view(center, visible):
			continue
		var passage := PackedVector2Array()
		if remove_mode or room.get("removing", false) or progress < 1:
			passage = TunnelArt.floor_outline(room_draw_path(slot), PASSAGE_RADIUS, 31 + slot * 7, room_draw_progress(slot, progress))
		var tint := Color("bc8f76") if room.get("removing", false) else NestArt.tint(room.kind)
		if progress > 0.45:
			var growth := (progress - 0.45) / 0.55
			var inner := NestArt.outline(room.kind, center, growth * 0.88)
			for j in 26:
				var grain := center + Vector2(fmod(j * 37.7, 114) - 57, fmod(j * 19.1, 52) - 26)
				if Geometry2D.is_point_in_polygon(grain, inner):
					draw_rect(Rect2(grain.round(), Vector2(2 + j % 2, 1)), Color(tint.darkened(0.22), 0.7))
			if progress >= 1.0:
				draw_room_details(room.kind, center)
		if remove_mode or room.get("removing", false):
			var perimeter := NestArt.outline(room.kind, center, 1.06)
			for j in perimeter.size():
				var next := (j + 1) % perimeter.size()
				if not Geometry2D.is_point_in_polygon(perimeter[j].lerp(perimeter[next], 0.5), passage):
					draw_line(perimeter[j], perimeter[next], WARNING_MARK if removal_slot != slot else Color("f6c298"), 2, true)
			draw_line(center - Vector2(7, 7), center + Vector2(7, 7), WARNING_MARK, 2, true)
			draw_line(center + Vector2(-7, 7), center + Vector2(7, -7), WARNING_MARK, 2, true)
		if progress < 1:
			var outline := NestArt.outline(room.kind, center)
			for j in range(0, outline.size(), 2):
				var next := (j + 1) % outline.size()
				if not Geometry2D.is_point_in_polygon(outline[j].lerp(outline[next], 0.5), passage):
					draw_line(outline[j], outline[next], tint.lightened(0.12), 1.2, true)
			if view_zoom() >= 0.7:
				draw_map_caption(center + Vector2(0, 5), tr("PERCENT") % int(progress * 100), 15)
			if colony.active_room() >= 0 and colony.rooms[colony.active_room()] == room and work_effects_visible():
				draw_excavation(center, progress, room.kind)
		if view_zoom() >= 0.7:
			var caption_size := 17 if controller.interface_preferences.large_text else 15
			draw_map_caption(center + Vector2(0, 44), tr(room.kind), caption_size)

func draw_room_plan_marks(route: PackedVector2Array, dug: float) -> void:
	for mark in range(1, 6):
		var fraction := mark / 6.0
		if fraction > dug + 0.08:
			var point := NestArt.point_along(route, fraction)
			draw_circle(point, 1.3, Color("a28b63", 0.45))

# The atlas is shared by every chamber. Only static lining is painted here;
# food, brood, waste, ore and ants still come from their live rendering layers.
static func chamber_prop_cell(prop: int) -> Rect2:
	return Rect2(Vector2((prop % 3) * 32, (prop / 3) * 24), Vector2(32, 24))

func draw_chamber_prop(prop: int, center: Vector2, factor: float = 1.0) -> void:
	var cell := chamber_prop_cell(prop)
	var dimensions := cell.size * factor
	# Pale live brood must read above its straw lining, even at phone scale.
	var tint := Color("b6c8bd") if prop == ChamberProp.POROUS else Color("b39d74") if prop == ChamberProp.BROOD else Color.WHITE
	draw_texture_rect_region(CHAMBER_PROPS, Rect2((center - dimensions * 0.5).round(), dimensions), cell, tint)

func draw_room_details(kind: String, center: Vector2) -> void:
	match kind:
		"NURSERY_ROOM":
			for j in 3:
				draw_chamber_prop(ChamberProp.BROOD, center + Vector2(-27 + j * 27, 6 if j == 1 else -3))
		"REARING_ROOM":
			for side in [-1, 1]:
				draw_chamber_prop(ChamberProp.BROOD, center + Vector2(side * 29, -3))
			draw_chamber_prop(ChamberProp.REST, center + Vector2(0, 9))
		"PANTRY_ROOM":
			for side in [-1, 1]:
				draw_chamber_prop(ChamberProp.DRY_BED, center + Vector2(side * 35, 0))
		"LIVING_ROOM":
			for side in [-1, 1]:
				for row in [-1, 1]:
					draw_chamber_prop(ChamberProp.REST, center + Vector2(side * 23, row * 8))
		"PROCESSING_ROOM":
			for side in [-1, 1]:
				draw_chamber_prop(ChamberProp.SLAB, center + Vector2(side * 30, 0))
		"VENTILATION_ROOM":
			for side in [-1, 1]:
				draw_chamber_prop(ChamberProp.POROUS, center + Vector2(side * 21, 2))
			for j in 3:
				var drift := fposmod(visual_time() * 0.25 + j * 0.33, 1.0)
				var point := (center + Vector2(-9 + j * 9, 12 - drift * 29)).round()
				draw_rect(Rect2(point, Vector2(1, 3)), Color("d7debf", sin(drift * PI) * 0.3))
		"REFUSE_ROOM":
			for side in [-1, 1]:
				draw_chamber_prop(ChamberProp.GRAVEL, center + Vector2(side * 18, 4))
		"GUARD_ROOM":
			for side in [-1, 1]:
				draw_chamber_prop(ChamberProp.ROOTS, center + Vector2(side * 32, -4))
		"MINE_ROOM":
			draw_chamber_prop(ChamberProp.CLAY, center + Vector2(-29, 1))
			draw_chamber_prop(ChamberProp.ROOTS, center + Vector2(29, 1))
		"FUNGUS_FARM":
			for j in 3:
				draw_chamber_prop(ChamberProp.MYCELIUM, center + Vector2(-29 + j * 29, 7 if j == 1 else -3))

func work_effects_visible() -> bool:
	var key := colony.work_key()
	for pose in actor_motion.poses.values():
		if pose.get("working", false) and int(pose.get("work_key", -1)) == key:
			return true
	return false

func draw_connections() -> void:
	for connection in colony.connections:
		var path := colony.connection_path(int(connection.a), int(connection.b))
		var progress: float = controller.visual_connection_progress(connection)
		if progress < 1 or connection.get("removing", false):
			var color := Color("d8b28c") if connection.get("removing", false) else Color("bdc69b")
			draw_path_marks(path, progress, color)
			var caption := NestArt.point_along(path, 0.5) + Vector2(0, 20)
			if view_zoom() >= 0.7:
				draw_map_caption(caption, tr("PASSAGE_PROGRESS") % int(progress * 100), 14)
		if remove_mode:
			var pair := Vector2i(int(connection.a), int(connection.b))
			var middle := NestArt.point_along(path, 0.5)
			draw_circle(middle, 8, Color("d19770", 0.55))
			var color := Color("ffe0aa") if controller.removal_connection == pair else WARNING_MARK
			draw_line(middle - Vector2(4, 4), middle + Vector2(4, 4), color, 1.5, true)
			draw_line(middle + Vector2(-4, 4), middle + Vector2(4, -4), color, 1.5, true)
	var job := colony.active_job()
	if not job.is_empty() and job.type == "connection" and work_effects_visible():
		draw_work_dust(controller.visual_work_front())

func draw_path_marks(path: PackedVector2Array, from: float, color: Color) -> void:
	var steps := maxi(2, int(path.size() / 2))
	for i in steps:
		var fraction := float(i) / steps
		if fraction >= from:
			draw_circle(NestArt.point_along(path, fraction), 1.2, color)

func draw_damp_soil() -> void:
	var center := MapLayout.DAMP_SOIL_CENTER
	var radius := MapLayout.DAMP_SOIL_RADIUS
	if not room_in_view(center, visible_world_rect()):
		return
	draw_colored_polygon(NestArt.pixel_edge(_ellipse_points(center, radius)), Color("4d5148", 0.62))
	draw_colored_polygon(EnvironmentArt._earth_pocket(center, radius * 0.93, 647), Color("485e54", 0.76))
	for i in 12:
		var grain := center + Vector2(sin(i * 2.4) * 0.7, cos(i * 3.8) * 0.52) * radius
		draw_rect(Rect2(grain.snapped(Vector2(2, 2)), Vector2(2 + i % 3 * 2, 2)), Color("8e9a7c", 0.48))

func draw_build_choices() -> void:
	if controller.active_tab != "build":
		return
	if selected_room == "FUNGUS_FARM" and view_zoom() >= 0.7:
		var center := MapLayout.DAMP_SOIL_CENTER
		if room_in_view(center, visible_world_rect()):
			var caption_size := 17 if controller.interface_preferences.large_text else 15
			draw_map_caption(center + Vector2(14, -MapLayout.DAMP_SOIL_RADIUS.y - 5), tr("DAMP_SOIL"), caption_size)
	# Free placement previews are supplied by the UI after validating the
	# exact soil position; unbuilt plots have no permanent markers.
	var preview: Dictionary = controller.placement_preview
	var source := int(controller.connection_source) if controller.connect_mode else int(preview.get("source", -2))
	if source == -2 and selected_room != "":
		source = int(controller.build_source)
	if source >= -1 and colony.room_is_open(source):
		var ring := NestArt.royal_outline(ROYAL_ART_SCALE) if source == -1 else NestArt.outline(str(colony.room_at(source).kind), colony.room_center(source))
		ring.append(ring[0])
		draw_polyline(ring, Color("234e41", 0.85), 5, true)
		draw_polyline(ring, Color("c9f3cb"), 2, true)
	if preview.is_empty():
		return
	var center: Vector2 = preview.center
	var color := Color("e8dfb7") if preview.get("valid", false) else WARNING_MARK
	var shape := NestArt.outline(str(preview.kind), center)
	draw_colored_polygon(shape, Color(color, 0.19))
	for j in range(0, shape.size(), 2):
		var next := (j + 1) % shape.size()
		draw_line(shape[j], shape[next], Color("3c392a", 0.8), 4, true)
		draw_line(shape[j], shape[next], color, 1.8, true)
	var path: PackedVector2Array = preview.get("path", PackedVector2Array())
	if path.size() > 1:
		draw_polyline(path, Color("234e41", 0.85), 5, true)
		draw_polyline(path, color, 1.8, true)

func draw_excavation(center: Vector2, progress: float, kind: String) -> void:
	var front := NestArt.excavation_front(center, progress, kind)
	if progress <= 0.45:
		front = controller.visual_work_front()
	draw_work_dust(front)

func draw_work_dust(front: Vector2) -> void:
	var stone := colony.work_hits_rock()
	# Small clods at a staffed excavation face; no detached, leg-like cracks.
	for j in 3:
		draw_rect(Rect2(front + Vector2(j * 3 - 4, -2 + j % 2), Vector2(2, 2)), Color("89999c") if stone else Color("88704b"))
	for j in 9:
		var time := fmod(visual_time() * 2.4 + j * 0.113, 1.0)
		var launch := Vector2((j % 3 - 1) * 14, -16 - j % 4 * 3)
		var point := front + launch * time + Vector2(0, 27 * time * time)
		var dust := Color("b9c5c8" if stone else "d7bd8b", 0.45 * (1 - time))
		draw_circle(point, 1 + time * 2, dust)
		if j % 2 == 0:
			draw_rect(Rect2(point.round(), Vector2(2, 2)), Color("a4b2b8" if stone else "c79b63", 1 - time))

# Continued excavation always adds visible volume. The right flank stays clear
# of surface seeds; later soil accumulates upward and to the left of the entry.
static func mound_profile(volume: float) -> Vector3:
	var amount := maxf(0, volume)
	var root_volume := sqrt(amount)
	return Vector3(26 + root_volume * 13, 16 + 42 * (1 - exp(-root_volume / 12)), 4 + log(1 + amount) * 9)

static func mound_outline(start_x: float, end_x: float, height: float) -> PackedVector2Array:
	var span := end_x - start_x
	return PackedVector2Array([Vector2(start_x, 267), Vector2(start_x + span * 0.15, 266 - height * 0.17), Vector2(start_x + span * 0.32, 266 - height * 0.52), Vector2(start_x + span * 0.47, 267 - height), Vector2(start_x + span * 0.55, 266 - height * 0.92), Vector2(start_x + span * 0.68, 267 - height * 0.62), Vector2(start_x + span * 0.84, 267 - height * 0.24), Vector2(end_x, 267)])

func draw_mound() -> void:
	if not colony.chamber_ready and colony.founding_tunnel_progress(visual_founding_time()) <= 0:
		return
	var volume := colony.mound_volume()
	var profile := mound_profile(volume)
	# A low right shoulder leaves the established surface foraging trail
	# clear, while the main left spoil heap keeps gaining height and width.
	var shoulder_height := 12 * (1 - exp(-maxf(volume, 0) / 2))
	var shapes := [mound_outline(331 - profile.x, 331, profile.z), mound_outline(351, 351 + profile.y, shoulder_height)]
	for i in shapes.size():
		var shape: PackedVector2Array = shapes[i]
		draw_colored_polygon(NestArt.pixel_edge(shape), Color("b49161"))
		var face := shape.duplicate()
		for j in range(1, face.size() - 1):
			face[j].y = minf(face[j].y + 2.0, 266.0)
		draw_colored_polygon(NestArt.pixel_edge(face), Color("886747"))
		var low_x: float = shape[0].x
		var span: float = shape[-1].x - low_x
		for j in 38 if i == 0 else 23:
			var point := Vector2(low_x + fmod(j * 31.7, span), 265 - fmod(j * 11.3, profile.z + 2)).round()
			if Geometry2D.is_point_in_polygon(point, face):
				draw_rect(Rect2(point, Vector2(2, 1 + j % 2)), Color("b69269") if j % 3 else Color("674e35"))
	for agent in colony.agents:
		if agent.phase == "spoil" and agent.travel >= 1.0 and agent.timer < 1.0:
			var fall := 1.0 - float(agent.timer)
			for j in 3:
				var point := Colony.SPOIL_PILE + Vector2(-4 - j * 2, -3 + fall * (5 + j))
				draw_rect(Rect2(point.round(), Vector2(2, 2)), Color("d8bc8e", 1 - fall * 0.5))

func draw_surface_opening() -> void:
	if not colony.chamber_ready and colony.founding_tunnel_progress(visual_founding_time()) <= 0:
		return
	var mouth := NestArt.SURFACE_OPENING
	var lip := PackedVector2Array([mouth + Vector2(-10, 0), mouth + Vector2(-8, -2), mouth + Vector2(-4, -2), mouth + Vector2(-2, -3), mouth + Vector2(4, -2), mouth + Vector2(8, -1), mouth + Vector2(10, 2), mouth + Vector2(6, 5), mouth + Vector2(-7, 4)])
	draw_colored_polygon(lip, Color("916e47"))
	draw_texture(NEST_ENTRANCE, mouth - Vector2(12, 3))
	var opening := PackedVector2Array([mouth + Vector2(-7, 0), mouth + Vector2(-3, -1), mouth + Vector2(4, -1), mouth + Vector2(7, 1), mouth + Vector2(5, 5), mouth + Vector2(-5, 5)])
	draw_colored_polygon(opening, TunnelArt.OPENING_SHADE)

func draw_royal_chamber() -> void:
	var growth := colony.founding_chamber_progress(visual_founding_time()) if not colony.chamber_ready else 1.0
	if growth <= 0.002:
		return
	var inner := NestArt.royal_outline(growth * ROYAL_ART_SCALE * 0.88)
	draw_cavity_tint(MapLayout.ROYAL_CENTER, inner, Color("ffe6a1"))
	for j in 35:
		var point := Vector2(143 + fmod(j * 41.1, 195), 376 + fmod(j * 19.7, 88))
		if Geometry2D.is_point_in_polygon(point, inner):
			draw_rect(Rect2(point.round(), Vector2(2, 1)), Color("ffe29b" if j % 3 else "cb945e"))
	if growth > 0.95:
		# The Queen's larger lined hollow, empty pantry and brood shelf leave
		# the same walking lane and all actual stock/brood anchors intact.
		draw_chamber_prop(ChamberProp.REST, Vector2(216, 436), 1.65)
		ellipse(Vector2(217, 421), Vector2(26, 11), Color("ffe4a3"))
		draw_chamber_prop(ChamberProp.DRY_BED, Vector2(172, 440))
		draw_chamber_prop(ChamberProp.BROOD, Vector2(277, 432), 1.8)

func draw_queen() -> void:
	var time := visual_founding_time()
	var phase := colony.founding_phase(time) if not colony.chamber_ready or (have_previous and not previous_ready) else "ready"
	if phase == "ready":
		ant(Vector2(218, 421), QUEEN_SCALE, sin(visual_time() * 0.5) * 0.035, true)
		return
	var route := NestArt.founding_tunnel()
	var first := NestArt.point_along(route, 0.0)
	var entry_heading := (NestArt.point_along(route, 0.02) - first).normalized()
	if phase == "approach":
		var t := clampf(time / Colony.FOUNDING_APPROACH_DURATION, 0, 1)
		var destination := first - entry_heading * QUEEN_MOUTH_REACH
		var position_ := Vector2(470, 250).lerp(destination, t)
		var facing := lerp_angle(PI, entry_heading.angle(), smoothstep(0.7, 1.0, t))
		ant(position_, QUEEN_SCALE, facing, true, true)
		return
	if phase == "tunnel":
		var fraction := colony.founding_tunnel_progress(time)
		var face := NestArt.point_along(route, fraction)
		var length := Colony._path_length_static(route)
		var body_distance := fraction * length - QUEEN_MOUTH_REACH
		var body := NestArt.point_along(route, body_distance / length) if body_distance >= 0 else first + entry_heading * body_distance
		var heading := (face - body).normalized()
		var position_ := body + heading * sin(visual_time() * 18) * 0.8
		ant(position_, QUEEN_SCALE, heading.angle(), true, true, 0, false, fmod(visual_time() * 1.5, 1) > 0.75)
		draw_founding_dust(face)
		return
	var progress := colony.founding_chamber_progress(time)
	var angle := PI + progress * TAU * 0.9
	var heading := Vector2(cos(angle), sin(angle)).normalized()
	var boundary := NestArt.royal_outline(progress * ROYAL_ART_SCALE * 0.95)
	var cursor := fposmod(angle, TAU) / TAU * boundary.size()
	var index := int(floor(cursor)) % boundary.size()
	var face := boundary[index].lerp(boundary[(index + 1) % boundary.size()], cursor - floor(cursor))
	var delta := face - Vector2(240, 420)
	if not delta.is_zero_approx():
		heading = delta.normalized()
	var position_ := face - heading * QUEEN_MOUTH_REACH + heading * sin(visual_time() * 18) * 0.8
	var settle_start := Colony.FOUNDING_APPROACH_DURATION + Colony.FOUNDING_TUNNEL_DURATION + Colony.FOUNDING_CHAMBER_DURATION
	var settle := clampf((time - settle_start) / Colony.FOUNDING_SETTLE_DURATION, 0, 1)
	position_ = position_.lerp(Vector2(218, 421), smoothstep(0, 1, settle))
	var facing := lerp_angle(heading.angle(), 0, smoothstep(0, 1, settle))
	ant(position_, QUEEN_SCALE, facing, true, true, 0, false, phase == "chamber" and fmod(visual_time() * 1.5, 1) > 0.75)
	if phase == "chamber":
		draw_founding_dust(face)

func draw_founding_dust(face: Vector2) -> void:
	for j in 6:
		var t := fmod(visual_time() * 2.5 + j * 0.17, 1)
		var point := face + Vector2((j % 3 - 1) * 9 * t, -10 * t + 20 * t * t)
		draw_rect(Rect2(point, Vector2(2, 2)), Color("ddbd87", 1 - t))

func draw_weather() -> void:
	if colony.rain_warning():
		draw_map_caption(Vector2(115, 211), tr("RAIN_APPROACHING"), 14, 180)
	if not colony.rain_active():
		return
	var rain := Rect2(MapLayout.WORLD_LEFT, 196, MapLayout.WORLD_WIDTH, MapLayout.GROUND_Y - 196)
	var visible := visible_world_rect(8).intersection(rain)
	if not visible.has_area():
		return
	draw_rect(visible, Color("48656c", 0.12))
	# Keep the draw count tied to screen width when the entire forest fits.
	var stride := maxi(1, roundi(1.0 / view_zoom()))
	var first := floori(visible.position.x / (14 * stride)) * stride
	for i in range(first, ceili(visible.end.x / 14), stride):
		var t := fposmod(visual_time() * 1.5 + i * 0.137, 1.0)
		var point := Vector2(i * 14 + fposmod(i * 7.3, 14) - t * 8, 196 + t * 62).round()
		draw_rect(Rect2(point, Vector2(1, 3)), Color("a6c4bd", 0.55))
		draw_rect(Rect2(point + Vector2(-1, 3), Vector2(1, 3)), Color("c8ddd2", 0.7))


func draw_carcass_haul() -> void:
	if colony.carcass_haul.is_empty() or colony.carcass_remaining <= 0:
		return
	var haul: Dictionary = colony.carcass_haul
	var progress := float(haul.progress)
	if controller.has_method("visual_haul_progress"):
		progress = float(controller.call("visual_haul_progress"))
	var moving: bool = haul.phase == "moving"
	# An arrived team first tucks the legs on the surface, then lifts the
	# body. A stopped team underground keeps it folded inside the same floor.
	var fold := 1.0 if moving or progress < 0.999 else clampf(float(haul.get("timer",0))/2.0,0,1)
	var angle := lerp_angle(0.12,colony.haul_angle(progress),smoothstep(0,1,fold))
	var point := colony.haul_position(progress)
	if moving:
		point += Vector2(-sin(angle),cos(angle))*sin(visual_time()*4.0)*0.18
	var scale_ := lerpf(SPIDER_SCALE,HAUL_BODY_SCALE,smoothstep(0,1,fold))
	draw_spider_body(point,angle,true,scale_,false,fold)

func draw_visitors() -> void:
	for body in colony.pending_carcasses:
		draw_spider_body(Vector2(body.x, body.y), -0.08, true, SPIDER_SCALE, false)
	if colony.carcass_remaining > 0 and colony.carcass_haul.is_empty():
		var remains := clampf(colony.carcass_remaining / 18.0, 0, 1)
		draw_spider_body(colony.carcass_position, 0.12, true, SPIDER_SCALE * (0.7 + remains * 0.3), false)
	var kind := colony.encounter_kind()
	if colony.encounter_warning():
		draw_map_caption(Vector2(115, 240), tr("SURFACE_WARNING_" + kind.to_upper()), 15, 220)
	if kind == "windfall" and colony.encounter_present():
		draw_windfall()
	if not colony.enemy_present():
		return
	var position_: Vector2 = colony.enemy_position()
	if have_previous and previous_enemy_present:
		position_ = previous_enemy.lerp(position_, visual_alpha())
	# The body faces left; visitors from the left side walk the other way.
	var angle := PI if colony.enemy_moves_right() else 0.0
	var fighting := false
	var nearest := 1000.0
	var opponent := position_
	for id in actor_motion.poses:
		var pose: Dictionary = actor_motion.poses[id]
		if not pose.get("fighting", false):
			continue
		var opponent_position: Vector2 = pose.get("render_position", pose.position)
		var distance: float = opponent_position.distance_to(position_)
		if distance < nearest:
			nearest = distance
			opponent = opponent_position
			fighting = true
	if fighting:
		var direction := (opponent - position_).normalized()
		angle = direction.angle() + PI
		var strike := fposmod(visual_time() * 1.8, 1.0)
		position_ += direction * (sin(strike / 0.24 * PI) * 4 if strike < 0.24 else 0)
	var damaged := fighting and fposmod(visual_time() * 3.0, 1.0) < 0.10
	if kind == "beetle":
		draw_beetle(position_, angle, damaged)
	else:
		_hunter_coat = kind == "hunter"
		draw_spider_body(position_, angle, false, HUNTER_SCALE if _hunter_coat else SPIDER_SCALE, damaged)
		_hunter_coat = false
	_health_bar_at = position_

func draw_beetle(position_: Vector2, angle: float, damaged: bool) -> void:
	draw_actor_transform(position_, angle, 1.0)
	ellipse(Vector2(2, 4), Vector2(17, 10), Color("3d3425", 0.23))
	var step := visual_time() * 6.0
	for side in [-1, 1]:
		for leg in 3:
			var root := Vector2(-6 + leg * 7, side * 6)
			var foot := root + Vector2(-3 + leg * 3 + sin(step + leg * 2.1 + side) * 2.0, side * 8)
			draw_line(root, foot, Color("2b2a22"), 2, false)
	ellipse(Vector2(3, 0), Vector2(14, 9), Color("20261c"))
	ellipse(Vector2(3, -1), Vector2(12, 7.5), Color("b9996b") if damaged else Color("3f5f3c"))
	draw_rect(Rect2(-5, -5, 10, 2), Color("6f9460"))
	draw_line(Vector2(-8, 0), Vector2(16, 0), Color("20261c"), 1, false)
	ellipse(Vector2(-12, 0), Vector2(5, 6), Color("2b2a22"))
	for side in [-1, 1]:
		draw_line(Vector2(-16, side * 2), Vector2(-21, side * 4), Color("6b5532"), 1.5, false)
	reset_world_transform()

func draw_windfall() -> void:
	for site in colony.surface_sites:
		for i in 8:
			var t := fposmod(visual_time() * 0.35 + i * 0.137, 1.0)
			var point := Vector2(float(site.x) + (i - 4) * 11 + sin(t * 9.0 + i) * 4, 205 + t * 46)
			draw_rect(Rect2(point, Vector2(4, 2) if i % 2 else Vector2(2, 3)), Color("b98a3d", 1.0 - t * 0.4) if i % 3 else Color("7f9a45", 1.0 - t * 0.4))

static func spider_leg_points(leg: int, side: int, dead: bool, step: float = 0.0, compacted: float = 0.0) -> PackedVector2Array:
	var root := Vector2(-7 + leg * 4, side * 3)
	var phase := step + leg * 1.7 + side
	var sway := sin(phase) * 2.5 if not dead else 0.0
	var lift := maxf(0.0, cos(phase)) * 2.0 if not dead else 0.0
	var spread := -16 + leg * 10
	var joint := Vector2(spread + roundf(sway), side * (12 + leg % 2 * 3))
	var foot := Vector2(spread + (-7 if leg < 2 else 7) - roundf(sway), side * (21 + leg % 2 * 2 - roundf(lift)))
	if dead:
		var fold := clampf(compacted,0,1)
		joint = Vector2(spread*0.75,side*(10+leg%2*3)).lerp(Vector2(spread*0.75,side*(6.0+leg%2*1.5)),fold)
		foot = Vector2(spread*0.4-2,side*(5+leg%2*2)).lerp(Vector2(spread*0.65-2,side*(3.0+leg%2*1.5)),fold)
	return PackedVector2Array([root,joint,foot])

func draw_spider_body(position_: Vector2, angle: float, dead: bool, body_scale: float, damaged: bool, compacted: float = 0.0) -> void:
	draw_actor_transform(position_, angle, body_scale)
	var fold := clampf(compacted,0,1)
	ellipse(Vector2(3,lerpf(4,1,fold)),Vector2(20,10).lerp(Vector2(18,7),fold),Color("3d3425",0.23))
	var outline := Color("51404a") if dead else Color("26223e")
	var shell := Color("807179") if dead else Color("a96d99") if damaged else Color("55477e")
	var highlight := Color("a49690") if dead else Color("e4a5b2") if damaged else Color("8771a9")
	var gold := Color("ae8b6d") if dead else Color("dda45f")
	var step := visual_time() * 8.0
	# Hard-edged shapes: eight legs, a waist and two bodies survive the pixel grid.
	# The hunter is rust orange with black bands, the spider dark with pale spots.
	var hunter := _hunter_coat and not dead
	if hunter:
		outline = Color("1c1108")
		shell = Color("d28a43") if not damaged else Color("c4a071")
		highlight = Color("e9b463")
		gold = Color("1c1108")
	for side in [-1, 1]:
		for leg in 4:
			var points := spider_leg_points(leg,side,dead,step,compacted)
			var joint := points[1]
			var foot := points[2]
			draw_polyline(points, outline, 3)
			draw_line(points[0], joint, shell, 1)
			draw_line(joint, joint.lerp(foot, 0.65), shell, 1)
			draw_rect(Rect2(joint.round() - Vector2.ONE, Vector2(2, 2)), gold)
			draw_rect(Rect2(foot.round() - Vector2.ONE, Vector2(2, 2)), outline)
	# Stepped outline, soft dorsal plates and two amber abdominal markings.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-5, -5), Vector2(-2, -5), Vector2(-2, -7), Vector2(3, -7), Vector2(3, -9),
		Vector2(12, -9), Vector2(12, -7), Vector2(16, -7), Vector2(16, -4), Vector2(19, -4),
		Vector2(19, 4), Vector2(16, 4), Vector2(16, 7), Vector2(12, 7), Vector2(12, 9),
		Vector2(2, 9), Vector2(2, 7), Vector2(-2, 7), Vector2(-2, 5), Vector2(-5, 5)
	]), outline)
	draw_rect(Rect2(-2, -5, 17, 10), shell)
	draw_rect(Rect2(3, -7, 9, 14), shell)
	draw_rect(Rect2(15, -3, 2, 6), shell)
	draw_rect(Rect2(3, -6, 7, 2), highlight)
	draw_rect(Rect2(6, -4, 7, 3), highlight)
	draw_rect(Rect2(5, 4, 8, 2), outline.lightened(0.14))
	if hunter:
		for x in [4, 9, 14]:
			draw_rect(Rect2(x, -6, 2, 12), outline)
	draw_rect(Rect2(10, -5, 3, 2), gold)
	draw_rect(Rect2(13, -2, 2, 3), gold)
	draw_rect(Rect2(-16, -5, 14, 10), outline)
	draw_rect(Rect2(-13, -7, 8, 14), outline)
	draw_rect(Rect2(-13, -5, 10, 10), shell)
	draw_rect(Rect2(-12, -5, 8, 2), highlight)
	for side in [-1, 1]:
		draw_polyline(PackedVector2Array([Vector2(-14, side * 2), Vector2(-18, side * 4), Vector2(-20, side * 2)]), outline, 2)
		draw_rect(Rect2(-19, side * 3 - 1, 2, 2), gold)
		var eye := Vector2(-15, side * 3)
		if dead:
			draw_line(eye + Vector2(-1, 0), eye + Vector2(3, 0), outline, 1)
		else:
			draw_rect(Rect2(eye + Vector2(-1, -2), Vector2(6, 4)), Color("18182e"))
			draw_rect(Rect2(eye + Vector2(0, -1), Vector2(4, 3)), Color("333558"))
			draw_rect(Rect2(eye + Vector2(0, -1), Vector2(2, 2)), Color("fff0cb"))
			draw_rect(Rect2(eye + Vector2(2, 1), Vector2.ONE), Color("a7cace"))
			draw_rect(Rect2(-9, side * 4 - 1, 2, 2), outline)
			draw_rect(Rect2(-9, side * 4 - 1, 1, 1), highlight)
	if dead:
		draw_rect(Rect2(5, -2, 8, 6), Color("b18576"))
		draw_rect(Rect2(7, -1, 7, 3), Color("d4ae91"))
	reset_world_transform()

func draw_surface_sites() -> void:
	var visible := visible_world_rect(5)
	var show_captions := view_zoom() >= 0.7
	for site in colony.surface_sites:
		var id := int(site.id)
		if not colony.surface_site_visible(id):
			continue
		var rain_seed := id == Colony.RAIN_SEED_SITE_ID
		var plant := {} if rain_seed else EnvironmentArt.surface_plant(site)
		var priority := int(site.get("priority",1))
		var center := Vector2(float(site.x), float(site.y))
		var wash := Vector2(center.x, MapLayout.GROUND_Y - 1)
		var label_y := surface_label_y(site)
		var marker := center+Vector2(SOURCE_MARKER_X,label_y-8)
		var bounds: Rect2 = Rect2(wash - Vector2(32, 14), Vector2(64, 24)) if rain_seed else plant.bounds
		if show_captions:
			bounds = bounds.merge(surface_caption_rect(site))
		if culling_enabled and not visible.intersects(bounds,true):
			continue
		var pieces := EnvironmentArt.surface_visible_units(site)
		if rain_seed:
			draw_colored_polygon(EnvironmentArt._earth_pocket(wash, Vector2(30, 8), 709), Color("4d5840"))
			draw_colored_polygon(EnvironmentArt._earth_pocket(wash, Vector2(24, 5), 709), Color("55726b"))
			draw_rect(Rect2(wash + Vector2(-14, -2), Vector2(11, 1)), Color("91a99c"))
			draw_rect(Rect2(wash + Vector2(10, 2), Vector2(6, 1)), Color("91a99c"))
		for branch in plant.get("branches", []):
			draw_polyline(branch,Color("795b36") if site.kind == "leaf" else Color("637b3b"),1.5 if site.kind == "leaf" else 1.0,false)
		if site.kind == "berry":
			# Berries grow on a coherent shrub; permanent small leaves are not
			# counted as the edible berries, which all disappear when harvested.
			for j in 7:
				var point: Vector2 = plant.base+Vector2(-25+(j%4)*16,-18-(j/4)*15)
				EnvironmentArt._pixel_crown(self,point,Vector2(13,10),Color("547f39") if j%2 else Color("6a9145"),j+127)
		for j in pieces:
			if rain_seed:
				var row := j / 6
				var seed := wash + Vector2(-19 + j % 6 * 7 + row * 3, -6 + row * 5 + j % 2)
				draw_plant_piece(seed, Colony.PLANT_FOOD_KINDS.find("seed"), 0.64)
				continue
			var point: Vector2 = plant.pieces[j].point
			match str(site.kind):
				"leaf":
					EnvironmentArt._pixel_crown(self,point,Vector2(17,11),Color("709b45") if j%3 else Color("86ad53"),int(plant.pieces[j].seed))
				"berry":
					draw_rect(Rect2(point+Vector2(-3,-3),Vector2(6,6)),Color("734153"))
					draw_rect(Rect2(point+Vector2(-3,-3),Vector2(3,2)),Color("b66c82"))
					draw_rect(Rect2(point+Vector2(0,-4),Vector2(2,2)),Color("394d2b"))
				"fruit":
					draw_rect(Rect2(point+Vector2(-5,-4),Vector2(10,7)),Color("bd6b37"))
					draw_rect(Rect2(point+Vector2(-4,-5),Vector2(7,9)),Color("d28a43"))
					draw_rect(Rect2(point+Vector2(-3,-4),Vector2(3,2)),Color("e9b463"))
					draw_line(point+Vector2(0,-5),point+Vector2(1,-8),Color("695035"),1,false)
				_:
					draw_rect(Rect2(point+Vector2(-2,-1),Vector2(4,2)),Color("dec784"))
					draw_rect(Rect2(point+Vector2(-1,-2),Vector2(2,4)),Color("c6a85d"))
		if show_captions:
			var text := tr("RAIN_SEED_SITE" if rain_seed else "SURFACE_"+str(site.kind).to_upper())+" · "+str(pieces)
			if not rain_seed and pieces == 0:
				text = tr("SURFACE_RECOVERS") % int(ceil(colony.surface_site_regrow_eta(id)/Colony.BASE_TEMPO/maxf(1,float(controller.speed))))
			var caption_font_size := 17 if controller.interface_preferences.large_text else 15
			draw_map_caption(center + Vector2(0, label_y), text, caption_font_size, 122 if priority != 1 else 130, id)
			if priority != 1:
				draw_rect(Rect2(marker - Vector2(8, 8), Vector2(16, 16)), Color("273723"))
			if priority == 2:
				var texture := priority_marker()
				if texture != null:
					draw_texture_rect(texture,Rect2(marker-Vector2(6,6),Vector2(12,12)),false)
			elif priority == 0:
				# Resting sources remain alive and regrow; the quiet pause mark
				# refers only to new departures, not the material already carried.
				for x in [-3,1]:
					draw_rect(Rect2(marker+Vector2(x,-4),Vector2(2,8)),Color("dac69e"))
