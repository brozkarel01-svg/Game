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
# The palette filter redraws the map; text is drawn again above it, sharp.
var _pixel_filter: ColorRect
var _caption_layer: Control
var _captions: Array = []
var _health_bar_at := Vector2.INF
var _hunter_coat := false
# Removal and invalid placement. A palette red, so the filter cannot turn it into soil or rim tan.
const WARNING_MARK := Color("b3472f")
const PIXEL_SHADER := preload("res://scripts/pixel_map.gdshader")
# Kept as an instance switch for native pixel-equivalence checks. Culling
# changes which offscreen work is submitted, never the camera or geometry.
var culling_enabled := true
const CULL_MARGIN := 50.0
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
enum ChamberProp { BROOD, DRY_BED, SLAB, REST, POROUS, GRAVEL, ROOTS, CLAY, MYCELIUM }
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
	return -48.0 if site.kind == "berry" else -13.0 if site.kind == "leaf" else -25.0

static func surface_caption_rect(site: Dictionary) -> Rect2:
	var center := Vector2(float(site.x),float(site.y))
	return Rect2(center+Vector2(-68,surface_label_y(site)-20),Vector2(148,28))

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
	_caption_layer = Control.new()
	_caption_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_caption_layer.draw.connect(_draw_captions)
	for layer: Control in [_pixel_filter, _caption_layer]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# Same arguments as draw_string, in map coordinates.
func caption(at: Vector2, text: String, align: HorizontalAlignment, width: float, font_size: int, color: Color) -> void:
	_captions.append([at, text, align, width, font_size, color])

func _draw_captions() -> void:
	_caption_layer.draw_set_transform(world_offset(), 0, Vector2.ONE * view_zoom())
	for item in _captions:
		_caption_layer.draw_string(font, item[0], item[1], item[2], item[3], item[4], item[5])
	if _health_bar_at.is_finite():
		_caption_layer.draw_rect(Rect2(_health_bar_at + Vector2(-19, -29), Vector2(38, 4)), Color("443b2b"))
		_caption_layer.draw_rect(Rect2(_health_bar_at + Vector2(-18, -28), Vector2(36 * colony.enemy_health / colony.enemy_max_health(), 2)), Color("d0a573"))
	# Hints stay attached to the viewport while the world moves underneath.
	_caption_layer.draw_set_transform(Vector2.ZERO)
	var hint_width := minf(font.get_string_size(tr("MAP_DRAG"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0, 235.0)
	_caption_layer.draw_style_box(_map_hint_style(), Rect2(6, 4, hint_width, 22))
	_caption_layer.draw_string(font, Vector2(14, 19), tr("MAP_DRAG"), HORIZONTAL_ALIGNMENT_LEFT, hint_width - 16, 11, Color("f0e6ce", 0.95))
	_caption_layer.draw_line(Vector2(475, 8), Vector2(475, 391), Color("251e18", 0.35), 3)
	var thumb := clampf(visible_fraction(), 0, 1) * 383.0
	var thumb_top: float = 8 + clampf(scroll_fraction(), 0, 1) * (383.0 - thumb)
	_caption_layer.draw_line(Vector2(475, thumb_top), Vector2(475, thumb_top + thumb), Color("d2c094", 0.7), 3)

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
	if cargo:
		if cargo_kind == "protein":
			draw_colored_polygon(PackedVector2Array([Vector2(14, -3), Vector2(20, -5), Vector2(23, 0), Vector2(20, 4), Vector2(15, 3)]), Color("563a34"))
			draw_rect(Rect2(16, -2, 5, 4), Color("ba7f6a"))
			draw_line(Vector2(17, -1), Vector2(20, 2), Color("e5bd9c"), 1)
		elif cargo_kind == "clay":
			draw_colored_polygon(PackedVector2Array([Vector2(14, -3), Vector2(18, -5), Vector2(23, -2), Vector2(22, 3), Vector2(16, 4)]), Color("7d5540"))
			draw_colored_polygon(PackedVector2Array([Vector2(15, -2), Vector2(18, -3), Vector2(21, -1), Vector2(20, 2), Vector2(16, 2)]), Color("b38c66"))
			draw_line(Vector2(17, -2), Vector2(20, -1), Color("d1b18a"), 1)
		elif cargo_style in ["berry","fruit"]:
			draw_circle(Vector2(18,-1),4,Color("7b3f58") if cargo_style == "berry" else Color("ab6243"))
			draw_circle(Vector2(17,-2),1.2,Color("dda488"))
		elif cargo_style == "seed":
			for j in 3:
				ellipse(Vector2(17+j%2*3,-2+j*2),Vector2(2.6,1.4),Color("d2bb7c"))
		else:
			draw_rect(Rect2(14, -4, 7, 7), Color("4c5931"))
			draw_rect(Rect2(15, -3, 5, 5), Color("b5c767"))
			draw_rect(Rect2(16, -2, 2, 2), Color("d6df91"))
	if dirt:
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
	draw_cavities()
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
	draw_surface_sites()
	draw_visitors()
	draw_weather()
	if _pixel_filter != null:
		# Cells move with the camera, so panning does not shimmer.
		_pixel_filter.material.set_shader_parameter("grid_phase", world_offset().posmod(1.0))
		_pixel_filter.material.set_shader_parameter("map_size", size)
		_caption_layer.queue_redraw()

static var _hint_style: StyleBoxFlat
static func _map_hint_style() -> StyleBoxFlat:
	if _hint_style == null:
		_hint_style = StyleBoxFlat.new()
		_hint_style.bg_color = Color("26382a", 0.78)
		_hint_style.set_corner_radius_all(7)
	return _hint_style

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
	var plant_amount := maxf(0.0, colony.food - colony.protein_food)
	var pantries := _stock_shares("PANTRY_ROOM", plant_amount)
	var seed_budget := maxi(1, 48 / pantries.size())
	for slot in pantries:
		var amount: float = pantries[slot]
		if int(slot) >= 0:
			var stock := room_center(int(slot))
			draw_seed_heap(stock + Vector2(-34, 6), amount * 0.58, 3 + int(slot), seed_budget)
			draw_seed_heap(stock + Vector2(33, 6), amount * 0.42, 7 + int(slot), seed_budget)
		else:
			draw_seed_heap(Vector2(172, 441), amount, 4)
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
			var origin := room_center(int(slot)) + Vector2(0, 10) if int(slot) >= 0 else Vector2(198, 452)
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
	var shape := PackedVector2Array([point + Vector2(-radius, -0.3), point + Vector2(-0.5, -radius), point + Vector2(radius, -radius * 0.5), point + Vector2(radius * 0.7, radius * 0.8), point + Vector2(-radius * 0.6, radius * 0.7)])
	draw_colored_polygon(shape, Color("95775b", alpha))
	draw_line(point + Vector2(-radius * 0.5, -radius * 0.4), point + Vector2(radius * 0.45, -radius * 0.6), Color("c6b08b", alpha), 0.9, true)

func draw_resource_patches() -> void:
	for patch in colony.resource_patches:
		var point := Vector2(float(patch.x), float(patch.y))
		var discovered: bool = patch.get("discovered", false)
		var remaining := maxf(0, float(patch.remaining))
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
				ellipse(shell, Vector2(3.4, 1.9), Color("745144"))
				draw_arc(shell, 2.8, PI + 0.2, TAU - 0.2, 7, Color("b18868"), 1, true)
			if remaining <= 0:
				draw_polyline(PackedVector2Array([point + Vector2(-9, 2), point + Vector2(-3, -1), point + Vector2(4, 1), point + Vector2(10, -1)]), Color("725e49", 0.7), 1, true)

func draw_protein_heap(center: Vector2, amount: float, processed: bool, variation: int, budget: int) -> void:
	for i in mini(int(ceil(amount)), budget):
		var layer := i / 5
		var piece := center + Vector2((i % 5 - 2) * (4.5 if processed else 5.0) + sin(i * 1.8), -layer * 3.0)
		draw_protein_piece(piece, processed, i + variation)

func draw_seed_heap(center: Vector2, amount: float, variation: int, budget: int = 48) -> void:
	var count := mini(int(ceil(amount * 1.2)), budget)
	if count <= 0:
		return
	ellipse(center + Vector2(0, 3), Vector2(15, 4), Color("775f3e", 0.24))
	# Layers taper toward the top, making stocks look piled rather than gridded.
	for i in count:
		var layer := i / 9
		var spread := maxf(5, 14 - layer * 1.6)
		var jitter := sin(i * 2.8 + variation)
		var grain := center + Vector2(sin(i * 2.399 + variation) * spread, 2 - layer * 2.6 + jitter * 1.6)
		var color := Color("b8aa6a") if i % 3 else Color("d1bd81")
		var seed := PackedVector2Array([grain + Vector2(-2, 0), grain + Vector2(-1, -2), grain + Vector2(2, -1), grain + Vector2(3, 1), grain + Vector2(0, 2)])
		draw_colored_polygon(seed, Color("6a6037"))
		draw_line(grain + Vector2(-0.5, -0.8), grain + Vector2(1.5, 0), color, 1.2)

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
	if tunnel_progress > 0:
		var path := NestArt.founding_tunnel()
		if path_in_view(path, 12.0, visible):
			tunnels.append({"path": path, "radius": 12.0, "seed": 17, "progress": tunnel_progress})
	var royal_growth := colony.founding_chamber_progress(visual_founding_time()) if not colony.chamber_ready else 1.0
	if royal_growth > 0.002 and (not culling_enabled or visible.intersects(Rect2(112, 357, 256, 130), true)):
		chambers.append({"outer": NestArt.royal_outline(royal_growth), "floor": NestArt.royal_outline(royal_growth * 0.95)})
	for room in colony.rooms:
		var progress := visual_room_progress(room)
		var center := room_center(int(room.slot))
		if progress > 0 or (colony.chamber_ready and colony.room_parent(room) == -1):
			var path := room_draw_path(int(room.slot))
			if path_in_view(path, 8.5, visible):
				tunnels.append({"path": path, "radius": 8.5, "seed": 31 + int(room.slot) * 7, "progress": room_draw_progress(int(room.slot), progress)})
		if progress > 0.45 and room_in_view(center, visible):
			var growth := (progress - 0.45) / 0.55
			var tint := Color("bc8f76") if room.get("removing", false) else NestArt.tint(room.kind)
			chambers.append({"outer": NestArt.outline(room.kind, center, growth), "floor": NestArt.outline(room.kind, center + Vector2(0, 1), growth * 0.92), "center": center, "kind": room.kind, "growth": growth, "tint": tint})
	for connection in colony.connections:
		var progress: float = controller.visual_connection_progress(connection)
		if progress > 0:
			var path := colony.connection_path(int(connection.a), int(connection.b))
			if path_in_view(path, 8.5, visible):
				tunnels.append({"path": path, "radius": 8.5, "seed": 200 + int(connection.a) * 9 + int(connection.b), "progress": progress})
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
		draw_colored_polygon(NestArt.pixel_edge(chamber.floor), Color("826849"))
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
	var colors := PackedColorArray([Color(tint, 0.32)])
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
			passage = TunnelArt.floor_outline(room_draw_path(slot), 8.5, 31 + slot * 7, room_draw_progress(slot, progress))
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
				caption(center + Vector2(-47, 5), tr("PERCENT") % int(progress * 100), HORIZONTAL_ALIGNMENT_CENTER, 94, 12, ink)
			if colony.active_room() >= 0 and colony.rooms[colony.active_room()] == room and work_effects_visible():
				draw_excavation(center, progress, room.kind)
		if view_zoom() >= 0.7:
			caption(center + Vector2(-66, 39), tr(room.kind), HORIZONTAL_ALIGNMENT_CENTER, 132, 11, tint.lightened(0.16))

func draw_room_plan_marks(route: PackedVector2Array, dug: float) -> void:
	for mark in range(1, 6):
		var fraction := mark / 6.0
		if fraction > dug + 0.08:
			var point := NestArt.point_along(route, fraction)
			draw_circle(point, 1.3, Color("a28b63", 0.45))

# The atlas is shared by every chamber. Only static lining is painted here;
# food, brood, waste, ore and ants still come from their live rendering layers.
func draw_chamber_prop(prop: int, center: Vector2, factor: float = 1.0) -> void:
	var cell := Rect2(Vector2((prop % 3) * 32, (prop / 3) * 24), Vector2(32, 24))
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
			var spot := NestArt.point_along(path, 0.5) + Vector2(-50, 17)
			if view_zoom() >= 0.7:
				caption(spot, tr("PASSAGE_PROGRESS") % int(progress * 100), HORIZONTAL_ALIGNMENT_CENTER, 100, 10, color)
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

func draw_build_choices() -> void:
	if controller.active_tab == "build" and controller.connect_mode:
		var source := int(controller.connection_source)
		if source >= -1:
			var ring := NestArt.royal_outline() if source == -1 else NestArt.outline(str(colony.room_at(source).get("kind","NURSERY_ROOM")),colony.room_center(source))
			if not ring.is_empty():
				ring.append(ring[0])
				draw_polyline(ring,Color("dce6ab",0.85),2.2,true)
	# Free placement previews are supplied by the UI after validating the
	# exact soil position; unbuilt plots have no permanent markers.
	var preview: Dictionary = controller.placement_preview
	if preview.is_empty():
		return
	var center: Vector2 = preview.center
	var color := Color("e8dfb7") if preview.get("valid", false) else WARNING_MARK
	var shape := NestArt.outline(str(preview.kind), center)
	draw_colored_polygon(shape, Color(color, 0.10))
	for j in range(0, shape.size(), 2):
		draw_line(shape[j], shape[(j + 1) % shape.size()], Color(color, 0.8), 1.4, true)
	var path: PackedVector2Array = preview.get("path", PackedVector2Array())
	if path.size() > 1:
		draw_polyline(path, Color(color, 0.16), 5, true)
		draw_polyline(path, Color(color, 0.65), 1.1, true)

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
	var volume := colony.excavated_volume()
	var profile := mound_profile(volume)
	# A low right shoulder leaves the established surface foraging trail
	# clear, while the main left spoil heap keeps gaining height and width.
	var shoulder_height := 12 * (1 - exp(-maxf(volume, 0) / 2))
	var shapes := [mound_outline(331 - profile.x, 331, profile.z), mound_outline(351, 351 + profile.y, shoulder_height)]
	for i in shapes.size():
		var shape: PackedVector2Array = shapes[i]
		draw_colored_polygon(shape, Color("886747"))
		var rim := shape.duplicate()
		rim.remove_at(rim.size() - 1)
		draw_polyline(rim, Color("b99a6d"), 1.5, true)
		var low_x: float = shape[0].x
		var span: float = shape[-1].x - low_x
		for j in 38 if i == 0 else 23:
			var point := Vector2(low_x + fmod(j * 31.7, span), 266 - fmod(j * 11.3, profile.z + 2))
			if Geometry2D.is_point_in_polygon(point, shape):
				ellipse(point, Vector2(1 + j % 3 * 0.4, 0.6 + j % 2 * 0.25), Color("c0a079", 0.65) if j % 3 else Color("674e35", 0.55))
	# The founding tunnel and queen retain the same clear entrance saddle.
	ellipse(Vector2(341, 264), Vector2(9, 3.5), Color("382d21"))
	draw_arc(Vector2(341, 264), 9, PI, TAU, 16, Color("c6a471"), 2, true)
	if not colony.active_job().is_empty() and colony.diggers() > 0:
		var crest := Vector2(331 - profile.x * 0.53, 267 - profile.z)
		for j in 5:
			var t := fmod(visual_time() * 0.7 + j * 0.2, 1.0)
			var point := crest.lerp(Vector2(331 - profile.x, 266), t) + Vector2(0, -sin(t * PI) * 3)
			ellipse(point, Vector2(1.2, 0.7), Color("d8bc8e", 1 - t * 0.5))

func draw_royal_chamber() -> void:
	var growth := colony.founding_chamber_progress(visual_founding_time()) if not colony.chamber_ready else 1.0
	if growth <= 0.002:
		return
	var inner := NestArt.royal_outline(growth * 0.88)
	for j in 35:
		var point := Vector2(143 + fmod(j * 41.1, 195), 376 + fmod(j * 19.7, 88))
		if Geometry2D.is_point_in_polygon(point, inner):
			draw_rect(Rect2(point.round(), Vector2(2, 1)), Color("ad8b5e"))
	if growth > 0.95:
		# The Queen's larger lined hollow, empty pantry and brood shelf leave
		# the same walking lane and all actual stock/brood anchors intact.
		draw_chamber_prop(ChamberProp.REST, Vector2(214, 422), 2.0)
		draw_chamber_prop(ChamberProp.DRY_BED, Vector2(172, 440))
		draw_chamber_prop(ChamberProp.BROOD, Vector2(277, 432), 2.0)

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
		var heading := (NestArt.point_along(route, minf(fraction + 0.006, 1)) - NestArt.point_along(route, maxf(0, fraction - 0.006))).normalized()
		var position_ := face - heading * QUEEN_MOUTH_REACH + heading * sin(visual_time() * 18) * 0.8
		ant(position_, QUEEN_SCALE, heading.angle(), true, true, 0, false, fmod(visual_time() * 1.5, 1) > 0.75)
		draw_founding_dust(face)
		return
	var progress := colony.founding_chamber_progress(time)
	var angle := PI + progress * TAU * 0.9
	var heading := Vector2(cos(angle), sin(angle)).normalized()
	var boundary := NestArt.royal_outline(progress * 0.95)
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
		caption(Vector2(25, 211), tr("RAIN_APPROACHING"), HORIZONTAL_ALIGNMENT_LEFT, 270, 11, Color("3e5350"))
	if not colony.rain_active():
		return
	for i in 34:
		var t := fposmod(visual_time() * 1.5 + i * 0.137, 1.0)
		var point := Vector2(fposmod(i * 83.7 + t * 24, 480), 196 + t * 69)
		draw_line(point, point + Vector2(-3, 9), Color("b8d2cc", 0.58), 1, true)
	draw_rect(Rect2(0, 196, 480, 71), Color("48656c", 0.12))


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
		caption(Vector2(25, 226), tr("SURFACE_WARNING_" + kind.to_upper()), HORIZONTAL_ALIGNMENT_LEFT, 270, 12, Color("683c2b"))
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
	var sway := sin(step + leg * 1.7 + side) * 2.5 if not dead else 0.0
	var spread := -16 + leg * 10
	var joint := Vector2(spread + sway, side * (12 + leg % 2 * 3))
	var foot := Vector2(spread + (-7 if leg < 2 else 7) - sway, side * (21 + leg % 2 * 2))
	if dead:
		var fold := clampf(compacted,0,1)
		joint = Vector2(spread*0.75,side*(10+leg%2*3)).lerp(Vector2(spread*0.75,side*(6.0+leg%2*1.5)),fold)
		foot = Vector2(spread*0.4-2,side*(5+leg%2*2)).lerp(Vector2(spread*0.65-2,side*(3.0+leg%2*1.5)),fold)
	return PackedVector2Array([root,joint,foot])

func draw_spider_body(position_: Vector2, angle: float, dead: bool, body_scale: float, damaged: bool, compacted: float = 0.0) -> void:
	draw_actor_transform(position_, angle, body_scale)
	var fold := clampf(compacted,0,1)
	ellipse(Vector2(3,lerpf(4,1,fold)),Vector2(20,10).lerp(Vector2(18,7),fold),Color("3d3425",0.23))
	var step := visual_time() * 8.0
	# Hard-edged shapes: eight legs, a waist and two bodies survive the pixel grid.
	# The hunter is rust orange with black bands, the spider dark with pale spots.
	var hunter := _hunter_coat and not dead
	var leg_color := Color("5a4632") if dead else Color("d28a43") if hunter else Color("453525")
	for side in [-1, 1]:
		for leg in 4:
			var points := spider_leg_points(leg,side,dead,step,compacted)
			draw_polyline(points, Color("1c1108"), 3.2, false)
			draw_line(points[0], points[1], leg_color, 1.8, false)
			if hunter:
				draw_line(points[1].lerp(points[2], 0.3), points[1].lerp(points[2], 0.65), leg_color, 1.8, false)
			else:
				draw_rect(Rect2(points[1] - Vector2(1.5, 1.5), Vector2(3, 3)), Color("8e7553") if dead else Color("715236"))
	var body := Color("c4a071") if damaged else Color("665038") if dead else Color("d28a43") if hunter else Color("453525")
	ellipse(Vector2(8.5, 0), Vector2(11.5, 9.2), Color("1c1108"))
	ellipse(Vector2(8.5, 0), Vector2(9.8, 7.6), body)
	if hunter:
		for x in [4.5, 10.0, 15.0]:
			draw_rect(Rect2(x - 1.25, -6, 2.5, 12), Color("1c1108"))
	else:
		ellipse(Vector2(8, -3), Vector2(6.0, 3.0), body.lightened(0.14))
		for spot in [Vector2(4, -1.5), Vector2(9, -1.5), Vector2(14, -1)]:
			draw_rect(Rect2(spot, Vector2(3, 3)), Color("c4a071"))
	ellipse(Vector2(-7.5, 0), Vector2(6.8, 6.4), Color("1c1108"))
	ellipse(Vector2(-7.5, 0), Vector2(5.2, 4.8), Color("c4a071") if damaged else Color("715236") if dead else Color("a8562f") if hunter else Color("573e2c"))
	for side in [-1, 1]:
		draw_polyline(PackedVector2Array([Vector2(-13, side * 2), Vector2(-18, side * 4), Vector2(-20, side * 1.5)]), Color("1c1108"), 2.4, false)
		if not dead:
			draw_rect(Rect2(-12.5, side * 2.5 - 1.25, 2.5, 2.5), Color("ffdf8c"))
	if dead:
		# Open chitin and pale tissue differ clearly from green seed cargo.
		draw_colored_polygon(PackedVector2Array([Vector2(6, -2), Vector2(13, -3), Vector2(16, 1), Vector2(11, 5), Vector2(5, 3)]), Color("ba7f6a"))
		draw_polyline(PackedVector2Array([Vector2(7, 0), Vector2(11, -0.5), Vector2(14, 2)]), Color("e5bd9c"), 1.5, false)
	reset_world_transform()

func draw_surface_sites() -> void:
	var visible := visible_world_rect(5)
	for site in colony.surface_sites:
		var plant := EnvironmentArt.surface_plant(site)
		var priority := int(site.get("priority",1))
		var center: Vector2 = plant.pickup
		var label_y := surface_label_y(site)
		var marker := center+Vector2(69,label_y-8)
		var bounds: Rect2 = plant.bounds
		if priority != 1:
			bounds = bounds.merge(Rect2(marker-Vector2(8,8),Vector2(16,16)))
		if culling_enabled and not visible.intersects(bounds,true):
			continue
		var pieces := EnvironmentArt.surface_visible_units(site)
		for branch in plant.branches:
			draw_polyline(branch,Color("795b36") if site.kind == "leaf" else Color("637b3b"),1.5 if site.kind == "leaf" else 1.0,false)
		if site.kind == "berry":
			# Berries grow on a coherent shrub; permanent small leaves are not
			# counted as the edible berries, which all disappear when harvested.
			for j in 7:
				var point: Vector2 = plant.base+Vector2(-25+(j%4)*16,-18-(j/4)*15)
				EnvironmentArt._pixel_crown(self,point,Vector2(13,10),Color("547f39") if j%2 else Color("6a9145"),j+127)
		for j in pieces:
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
		if view_zoom() >= 0.7:
			var text := tr("SURFACE_"+str(site.kind).to_upper())+" · "+str(pieces)
			if pieces == 0:
				text = tr("SURFACE_RECOVERS") % int(ceil(colony.surface_site_regrow_eta(int(site.id))/Colony.BASE_TEMPO/maxf(1,float(controller.speed))))
			# Labels stay beside the source and never obscure its changing crown.
			caption(center+Vector2(-65,label_y),text,HORIZONTAL_ALIGNMENT_CENTER,130,11,Color("304225"))
			if priority == 2:
				var texture := priority_marker()
				if texture != null:
					draw_rect(Rect2(marker-Vector2(8,8),Vector2(16,16)),Color(0.16,0.20,0.13,0.82))
					draw_texture_rect(texture,Rect2(marker-Vector2(6,6),Vector2(12,12)),false)
			elif priority == 0:
				# Resting sources remain alive and regrow; the quiet pause mark
				# refers only to new departures, not the material already carried.
				for x in [-3,1]:
					draw_rect(Rect2(marker+Vector2(x,-4),Vector2(2,8)),Color("675c45"))
