class_name EnvironmentArt
extends RefCounted

# One woodland map. Rock landmarks are shared with corridor planning, so
# blocked shortcuts stay visibly solid while nearby safe passages can connect.
static var _root_cache: Array[Dictionary] = []
static var _rock_cache: Array[Dictionary] = []
static var _tree_cache: Array[Dictionary] = []
static var _soil_cache: Dictionary = {}
static var _plant_cache: Dictionary = {}
static var _foliage_cache: Dictionary = {}
static var _foliage_bytes := 0
const FOLIAGE_CACHE_LIMIT := 256
const FOLIAGE_BYTE_LIMIT := 8 * 1024 * 1024
const LEAF_TREE_SITES := {1: 1, 4: 4}
const PIXEL := 3.0

# The surface and roots share these positions. Moving a crown never leaves
# an underground tree root floating away from its trunk.
const TREE_BASES := [Vector2(54, 267), Vector2(204, 267), Vector2(444, 267),
	Vector2(-894, 267), Vector2(-706, 267), Vector2(-534, 267), Vector2(-365, 267), Vector2(-177, 267),
	Vector2(626, 267), Vector2(817, 267), Vector2(1009, 267), Vector2(1207, 267), Vector2(1379, 267)]

static func rocks() -> Array[Dictionary]:
	if _rock_cache.is_empty():
		_rock_cache.assign(MapLayout.ROCKS)
	return _rock_cache

static func draw(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(MapLayout.WORLD_LEFT, MapLayout.WORLD_TOP, MapLayout.WORLD_WIDTH, MapLayout.WORLD_BOTTOM - MapLayout.WORLD_TOP), Color("a4743f"))
	_draw_woodland(canvas)
	# Broad, uneven deposits read as compacted soil rather than tiled noise.
	_band(canvas, 270, 310, Color("805128"), 1)
	_band(canvas, 313, 377, Color("89592c"), 3)
	_band(canvas, 377, 451, Color("936334"), 7)
	_band(canvas, 454, 522, Color("9b6b3a"), 4)
	_band(canvas, 522, 605, Color("a77642"), 9)
	_band(canvas, 605, 691, Color("ad7c48"), 12)
	_band(canvas, 691, 788, Color("b1824c"), 14)
	_band(canvas, 788, 878, Color("aa7843"), 16)
	_band(canvas, 878, 979, Color("a36f3c"), 20)
	_band(canvas, 979, 1095, Color("a87440"), 24)
	_band(canvas, 1095, 1191, Color("b08049"), 27)
	_band(canvas, 1191, 1292, Color("a77643"), 31)
	_band(canvas, 1292, MapLayout.WORLD_BOTTOM, Color("9b693b"), 34)
	var soil := soil_details()
	for patch in soil.patches:
		canvas.draw_colored_polygon(patch.shape, patch.tone)
	var grain_tones := [Color("c69a5a", 0.45), Color("714421", 0.4), Color("d1a869", 0.36)]
	for i in soil.grains.size():
		# A few retained batches replace thousands of individual grain calls.
		canvas.draw_multiline(soil.grains[i], grain_tones[i], 1, false)
	for chip in soil.chips:
		canvas.draw_colored_polygon(chip, Color("d3a86b", 0.37))
	for crack in soil.cracks:
		canvas.draw_polyline(crack, Color("744722", 0.26), 1, false)
	_draw_roots(canvas)
	for rock in rocks():
		_draw_rock(canvas, rock)
	_draw_surface(canvas)

static func _noise(index: int, salt: int) -> float:
	return fposmod(sin(index * 91.317 + salt * 37.171) * 43758.5453, 1.0)

# All samples use continuous world coordinates. Panning across the former
# 480-pixel edge never reveals a repeated texture tile or a soil-band seam.
static func _band(canvas: CanvasItem, top: float, bottom: float, tone: Color, seed: int) -> void:
	var polygon := PackedVector2Array()
	var samples := int(ceil(MapLayout.WORLD_WIDTH / 24.0))
	for i in samples + 1:
		var x := minf(MapLayout.WORLD_RIGHT, MapLayout.WORLD_LEFT + i * 24.0)
		var world_sample := x / 24.0
		polygon.append(Vector2(x, clampf(top + sin(world_sample * 0.67 + seed) * 4 + sin(world_sample * 1.7 + seed * 2) * 2, 267, MapLayout.WORLD_BOTTOM)))
	for i in range(samples, -1, -1):
		var x := minf(MapLayout.WORLD_RIGHT, MapLayout.WORLD_LEFT + i * 24.0)
		var world_sample := x / 24.0
		polygon.append(Vector2(x, clampf(bottom + sin(world_sample * 0.59 + seed * 2) * 5 + cos(world_sample * 1.9) * 2, 267, MapLayout.WORLD_BOTTOM)))
	canvas.draw_colored_polygon(polygon, tone)

static func _earth_pocket(center: Vector2, radius: Vector2, seed: int) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for i in 14:
		var angle := TAU * i / 14.0
		var reach := 0.77 + _noise(i, seed) * 0.23
		shape.append((center + Vector2(cos(angle), sin(angle)) * radius * reach).round())
	return shape

# Small deterministic features are cached independently from the draw list so
# tests, camera resets and redraws reuse the same bounded terrain allocation.
static func soil_details() -> Dictionary:
	if _soil_cache.is_empty():
		var patches: Array[Dictionary] = []
		for i in 46:
			var center := Vector2(MapLayout.WORLD_LEFT + 90 + _noise(i, 177) * (MapLayout.WORLD_WIDTH - 180), 355 + _noise(i, 181) * 925)
			var radius := Vector2(38 + _noise(i, 191) * 67, 12 + _noise(i, 193) * 25)
			# Warm clay, compacted dark loam and quiet sandy mineral beds.
			var tones := [Color("b77a41", 0.26), Color("794d29", 0.2), Color("d1a461", 0.2)]
			patches.append({"shape": _earth_pocket(center, radius, 211 + i * 7), "tone": tones[i % 3], "kind": "clay" if i % 3 == 0 else "loam"})
		for i in TREE_BASES.size():
			var center: Vector2 = TREE_BASES[i] + Vector2(5 - _noise(i, 217) * 10, 43 + _noise(i, 223) * 20)
			patches.append({"shape": _earth_pocket(center, Vector2(34 + _noise(i, 227) * 22, 13 + _noise(i, 229) * 8), 233 + i * 3), "tone": Color("6b4928", 0.19), "kind": "root_pocket"})
		var grains: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
		for i in 3600:
			var point := Vector2(MapLayout.WORLD_LEFT + 2 + _noise(i, 4) * (MapLayout.WORLD_WIDTH - 5), 280 + _noise(i, 13) * (MapLayout.WORLD_BOTTOM - 284)).round()
			grains[i % 3].append(point)
			grains[i % 3].append(point + Vector2(1 + i % 3, 0))
		var chips: Array[PackedVector2Array] = []
		for i in 310:
			var point := Vector2(MapLayout.WORLD_LEFT + 8 + _noise(i, 23) * (MapLayout.WORLD_WIDTH - 16), 291 + _noise(i, 17) * (MapLayout.WORLD_BOTTOM - 300))
			chips.append(PackedVector2Array([point + Vector2(-3, 0), point + Vector2(0, -2), point + Vector2(4, 1), point + Vector2(1, 3)]))
		var cracks: Array[PackedVector2Array] = []
		for i in 175:
			var point := Vector2(MapLayout.WORLD_LEFT + 8 + _noise(i, 41) * (MapLayout.WORLD_WIDTH - 40), 291 + _noise(i, 53) * (MapLayout.WORLD_BOTTOM - 300))
			cracks.append(PackedVector2Array([point, point + Vector2(9, -2), point + Vector2(15, 1), point + Vector2(24, 0)]))
		_soil_cache = {"patches": patches, "grains": grains, "chips": chips, "cracks": cracks}
	return _soil_cache

static func _smooth(anchors: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(anchors.size() - 1):
		var a := anchors[maxi(0, i - 1)]
		var b := anchors[i]
		var c := anchors[i + 1]
		var d := anchors[mini(anchors.size() - 1, i + 2)]
		for j in 7:
			var t := j / 7.0
			points.append(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t * t * t))
	points.append(anchors[-1])
	return points

static func _root_polygon(path: PackedVector2Array, width: float, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in path.size():
		var tangent := (path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		var t := float(i) / (path.size() - 1)
		var radius := maxf(0.24, width * pow(1 - t, 0.75))
		left.append(path[i] + offset + normal * radius)
		right.append(path[i] + offset - normal * radius)
	right.reverse()
	left.append_array(right)
	return left

# Built once alongside the static environment draw list. Curves, ribbons and
# rootlets do not need new allocations when the colony or camera animates.
static func roots() -> Array[Dictionary]:
	if _root_cache.is_empty():
		var branches: Array[Dictionary] = []
		var forks: Array[Dictionary] = []
		for i in TREE_BASES.size():
			var base: Vector2 = TREE_BASES[i]
			# A visible tree is about 100px tall. Its main root is now 130–225px,
			# rather than a nine-pixel ribbon travelling over a kilometre of soil.
			var depth := 135.0 + _noise(i,391) * 90.0
			var lean := (_noise(i,359)-0.5) * 65.0
			var anchors := PackedVector2Array([base])
			for j in range(1,7):
				var t := float(j)/6.0
				var x := clampf(base.x+lean*t+sin(j*1.4+i)*9*t,MapLayout.WORLD_LEFT+12,MapLayout.WORLD_RIGHT-12)
				anchors.append(Vector2(x,base.y+depth*t))
			branches.append({"a":anchors,"w":2.5+_noise(i,367)*0.7,"tree":i})
			for j in 3:
				var start: Vector2 = anchors[1+j]
				var side := -1.0 if (i+j)%2 else 1.0
				var tip := start+Vector2(side*(29+_noise(i+j,373)*43),30+_noise(i,j+379)*36)
				tip = tip.clamp(Vector2(MapLayout.WORLD_LEFT+6,268),Vector2(MapLayout.WORLD_RIGHT-6,MapLayout.WORLD_BOTTOM-1))
				forks.append({"a":PackedVector2Array([start,start.lerp(tip,0.4)+Vector2(side*6,-3),start.lerp(tip,0.7)+Vector2(-side*3,3),tip]),"w":0.8+_noise(i+j,383)*0.6,"tree":i})
		branches.append_array(forks)
		for i in branches.size():
			var branch := branches[i]
			var path := _smooth(PackedVector2Array(branch.a))
			var width: float = branch.w
			var rootlets: Array[PackedVector2Array] = []
			for j in range(5,path.size()-2,8):
				var tangent := (path[j+1]-path[j-1]).normalized()
				var normal := Vector2(-tangent.y,tangent.x)
				var side := -1.0 if (j+i)%2 else 1.0
				var start := path[j]+normal*width*pow(1-float(j)/path.size(),0.75)*side*0.7
				var finish := start+normal*(4+_noise(j,i+9)*8)*side+tangent*5
				finish = finish.clamp(Vector2(MapLayout.WORLD_LEFT+1,268),Vector2(MapLayout.WORLD_RIGHT-1,MapLayout.WORLD_BOTTOM-1))
				rootlets.append(PackedVector2Array([start,start.lerp(finish,0.55)-tangent,finish]))
			_root_cache.append({"path":path,"width":width,"shadow":_root_polygon(path,width+0.45,Vector2(0.5,0.5)),"body":_root_polygon(path,width),"rootlets":rootlets,"tree":branch.tree})
	return _root_cache

static func _draw_roots(canvas: CanvasItem) -> void:
	for root in roots():
		canvas.draw_colored_polygon(root.shadow,Color("75502e"))
		canvas.draw_colored_polygon(root.body,Color("bea26e"))
		for rootlet in root.rootlets:
			canvas.draw_polyline(rootlet,Color("d2b682",0.75),0.8,false)
		var path: PackedVector2Array = root.path
		for j in range(3,path.size()-2,7):
			if float(root.width)*(1-float(j)/path.size()) > 1.1:
				canvas.draw_line(path[j]+Vector2(-0.5,0),path[j+1]+Vector2(-0.5,0),Color("e1c38a"),0.8,false)

static func _draw_rock(canvas: CanvasItem, rock: Dictionary) -> void:
	var center: Vector2 = rock.center
	var radius: Vector2 = rock.radius
	var seed: int = rock.seed
	var shape := PackedVector2Array()
	for j in 9:
		var angle := TAU * j / 9.0
		var variation := 0.82 + _noise(j, seed) * 0.18
		shape.append(center + Vector2(cos(angle), sin(angle)) * radius * variation)
	var shadow := PackedVector2Array()
	for point in shape:
		shadow.append(point + Vector2(2, 3))
	canvas.draw_colored_polygon(shadow, Color("67543c"))
	canvas.draw_colored_polygon(shape, Color("727c80"))
	var face_a := PackedVector2Array([shape[5], shape[6], shape[7], shape[8], center + Vector2(4, 1)])
	canvas.draw_colored_polygon(face_a, Color("95a0a0"))
	var face_b := PackedVector2Array([shape[0], shape[1], shape[2], shape[3], center + Vector2(4, 1)])
	canvas.draw_colored_polygon(face_b, Color("5e6c72"))
	canvas.draw_polyline(PackedVector2Array([center + Vector2(-radius.x * 0.55, -3), center + Vector2(-3, -radius.y * 0.18), center + Vector2(2, radius.y * 0.48)]), Color("48575e"), 1.1, false)
	for j in 5:
		var point := center + Vector2((_noise(j, seed + 2) - 0.5) * radius.x, (_noise(j, seed + 7) - 0.5) * radius.y)
		canvas.draw_rect(Rect2(point.round(), Vector2(2, 1)), Color("b5beb2", 0.7))

static func _crown_shape(center: Vector2, radius: Vector2, seed: int) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for j in 24:
		var angle := TAU * j / 24.0
		var edge := 0.84 + _noise(j, seed) * 0.16
		var point := center + Vector2(cos(angle), sin(angle)) * radius * edge
		# Two-pixel facets give the foliage the same drawn-pixel character as
		# the ants, with an irregular silhouette instead of perfect circles.
		point = (point / 2.0).round() * 2.0
		point.x = clampf(point.x, MapLayout.WORLD_LEFT, MapLayout.WORLD_RIGHT)
		point.y = maxf(point.y, MapLayout.WORLD_TOP)
		shape.append(point)
	return shape

static func trees() -> Array[Dictionary]:
	if _tree_cache.is_empty():
		var heights := [106.0, 113.0, 102.0]
		for i in TREE_BASES.size():
			var base: Vector2 = TREE_BASES[i]
			var height: float = heights[i] if i < heights.size() else 96.0 + _noise(i, 317) * 20.0
			var crown := base + Vector2(-4 if i % 2 == 0 else 4, -height)
			var trunk := _smooth(PackedVector2Array([base, base + Vector2(-4, -28), base + Vector2(-1, -61), crown + Vector2(-3, 4)]))
			var branches: Array[PackedVector2Array] = []
			for direction in [-1, 1]:
				var fork := _smooth(PackedVector2Array([base + Vector2(-2, -51), crown + Vector2(direction * 17, 19), crown + Vector2(direction * 31, 6)]))
				branches.append(_root_polygon(fork, 1.8))
			var canopies: Array[Dictionary] = []
			var clusters := [Vector2(-20, 5), Vector2(17, 3), Vector2(0, 14), Vector2(-8, -9), Vector2(16, -7)]
			for j in clusters.size():
				var center: Vector2 = crown + clusters[j]
				var crown_scale := Vector2.ONE if i < 3 else Vector2(0.86 + _noise(i, 331) * 0.28, 0.84 + _noise(i, 337) * 0.22)
				var radius := (Vector2(26, 21) if j != 2 else Vector2(34, 18)) * crown_scale
				var shape := _crown_shape(center, radius, 14 + i * 13 + j * 5)
				var highlights: Array[Rect2] = []
				for k in 8:
					var angle := _noise(k, i * 13 + j + 4) * TAU
					var point := center + Vector2(cos(angle), sin(angle)) * radius * (0.18 + _noise(k, j + 11) * 0.39)
					highlights.append(Rect2(point.round(), Vector2(3 + k % 3, 2)))
				canopies.append({"shape": shape, "highlights": highlights})
			_tree_cache.append({"base": base, "trunk": _root_polygon(trunk, 4.4 if i == 1 else 3.8), "light": _root_polygon(trunk, 1.1, Vector2(-1.2, 0)), "branches": branches, "canopies": canopies, "height":height,"root_depth_limit":height*2.25,"harvest_site":int(LEAF_TREE_SITES.get(i,-1)),"tone_shift": (_noise(i, 347) - 0.5) * 0.07 if i >= 3 else 0.0})
	return _tree_cache

# Block clusters are raster-pixel art: every square is on the same 3px grid,
# rather than a vector circle with a few arbitrary rectangular highlights.
static func foliage_cache_info() -> Dictionary:
	return {"textures":_foliage_cache.size(),"bytes":_foliage_bytes,"limit":FOLIAGE_BYTE_LIMIT}

static func _pixel_crown(canvas: CanvasItem, center: Vector2, radius: Vector2, tone: Color, seed: int) -> void:
	var key := hash([radius,tone,seed])
	var crown: Dictionary
	if _foliage_cache.has(key):
		crown = _foliage_cache[key]
		_foliage_cache.erase(key)
		_foliage_cache[key] = crown
	else:
		var extent := Vector2i(ceil(radius.x/PIXEL),ceil(radius.y/PIXEL))
		var size := (extent*2+Vector2i.ONE)*int(PIXEL)
		var image := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
		image.fill(Color.TRANSPARENT)
		for y in range(-extent.y,extent.y+1):
			for x in range(-extent.x,extent.x+1):
				var relative := Vector2(x*PIXEL,y*PIXEL)/radius
				if relative.length_squared() > 0.86+_noise(x+y*33,seed)*0.2:
					continue
				var n := _noise(x+y*77,seed)
				var color := tone.lightened(0.09) if y < 0 and n > 0.66 else tone.darkened(0.12) if y > 1 and n < 0.4 else tone
				image.fill_rect(Rect2i((Vector2i(x,y)+extent)*int(PIXEL),Vector2i.ONE*int(PIXEL)),color)
		var bytes := size.x*size.y*4
		while not _foliage_cache.is_empty() and (_foliage_cache.size() >= FOLIAGE_CACHE_LIMIT or _foliage_bytes+bytes > FOLIAGE_BYTE_LIMIT):
			var oldest = _foliage_cache.keys()[0]
			_foliage_bytes -= int(_foliage_cache[oldest].bytes)
			_foliage_cache.erase(oldest)
		crown = {"texture":ImageTexture.create_from_image(image),"offset":-Vector2(extent)*PIXEL,"bytes":bytes}
		_foliage_cache[key] = crown
		_foliage_bytes += bytes
	canvas.draw_texture(crown.texture,(center/PIXEL).round()*PIXEL+Vector2(crown.offset))

static func _draw_woodland(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(MapLayout.WORLD_LEFT,MapLayout.WORLD_TOP,MapLayout.WORLD_WIDTH,139),Color("adc7d1"))
	canvas.draw_rect(Rect2(MapLayout.WORLD_LEFT,184,MapLayout.WORLD_WIDTH,83),Color("b7c9bb"))
	# Quiet pixel clouds and a small warm sun keep the surface a woodland
	# landscape rather than a flat strip behind the ant paths.
	canvas.draw_rect(Rect2(298,140,30,12),Color("e9c568"))
	canvas.draw_rect(Rect2(304,134,18,24),Color("f3cf70"))
	canvas.draw_rect(Rect2(307,137,12,18),Color("ffdf8c"))
	for i in 6:
		var x := MapLayout.WORLD_LEFT+105+i*405
		var y := 143+i%2*9
		canvas.draw_rect(Rect2(x,y,56,9),Color("d5dfd8"))
		canvas.draw_rect(Rect2(x+8,y-6,34,15),Color("e0e7df"))
		canvas.draw_rect(Rect2(x+20,y-9,16,6),Color("e0e7df"))
	# Three tree planes: blue-green distance, sage middle, warm foreground.
	for plane in 3:
		var spacing: float = [47.0,63.0,82.0][plane]
		var color: Color = [Color("9bb5a2"),Color("87a17d"),Color("72935f")][plane]
		for i in int(ceil(MapLayout.WORLD_WIDTH/spacing))+1:
			var x := MapLayout.WORLD_LEFT+i*spacing-plane*11
			var top: float = [191.0,184.0,183.0][plane]+_noise(i,81+plane)*17
			canvas.draw_rect(Rect2(x+12,top+10,3+plane,262-top-10),color.darkened(0.07))
			_pixel_crown(canvas,Vector2(x+12,top),Vector2(27+plane*4,22+plane*5),color,i+39+plane*23)
	for i in trees().size():
		var tree: Dictionary = trees()[i]
		canvas.draw_colored_polygon(tree.trunk,Color("665139"))
		for branch in tree.branches:
			canvas.draw_colored_polygon(branch,Color("665139"))
		canvas.draw_colored_polygon(tree.light,Color("9f8455"))
		var base: Vector2 = tree.base
		for j in 7:
			canvas.draw_rect(Rect2((base+Vector2(-2-j%2,-17-j*10)).round(),Vector2(1,4)),Color("493f31"))
		# Resource trees have live canopy in NestRenderer. Baking a second full
		# crown here would hide the loss of leaves from their real stock.
		if int(tree.harvest_site) < 0:
			for j in tree.canopies.size():
				var shape: PackedVector2Array = tree.canopies[j].shape
				var bounds := Rect2(shape[0],Vector2.ZERO)
				for point in shape: bounds = bounds.expand(point)
				var tones := [Color("4c743f"),Color("5b8246"),Color("426b3c"),Color("71934e"),Color("7e9e55")]
				_pixel_crown(canvas,bounds.get_center(),bounds.size*0.5,tones[j].lightened(float(tree.tone_shift)),14+i*13+j*5)
		canvas.draw_rect(Rect2(base+Vector2(-6,-3),Vector2(12,4)),Color("79633e"))

static func _draw_surface(canvas: CanvasItem) -> void:
	# Soft distant vegetation gives depth above the cut, without hiding activity.
	for i in 65:
		var base := Vector2(MapLayout.WORLD_LEFT + i * 37 + 8, 249)
		var leaf_tone := Color("82a565", 0.5)
		canvas.draw_colored_polygon(PackedVector2Array([base, base + Vector2(-9, -10), base + Vector2(-4, -15), base + Vector2(1, -4), base + Vector2(8, -12), base + Vector2(12, -8)]), leaf_tone)
	# An uneven humus line hides the roots' attachment and anchors the grass.
	var humus := PackedVector2Array([Vector2(MapLayout.WORLD_LEFT, 264)])
	for i in 121:
		var x := MapLayout.WORLD_LEFT + i * 20.0
		humus.append(Vector2(x, 263 + sin(x / 20.0 * 1.7) * 1.6))
	humus.append(Vector2(MapLayout.WORLD_RIGHT, 275))
	humus.append(Vector2(MapLayout.WORLD_LEFT, 275))
	canvas.draw_colored_polygon(humus, Color("4d6634"))
	for i in 214:
		var x := minf(MapLayout.WORLD_RIGHT - 8, MapLayout.WORLD_LEFT + i * 11.3)
		var height := 8 + _noise(i, 2) * 12
		var grass := PackedVector2Array([Vector2(x, 265), Vector2(x - 1, 257), Vector2(x - 6, 265 - height)])
		canvas.draw_polyline(grass, Color("688e40") if i % 2 else Color("86a64c"), 1.0, false)
		if i % 3 == 0:
			canvas.draw_polyline(PackedVector2Array([Vector2(x, 265), Vector2(x + 3, 257), Vector2(x + 8, 251 - _noise(i, 4) * 5)]), Color("557a38"), 1.0, false)
	for i in 30:
		var leaf := Vector2(MapLayout.WORLD_LEFT + 32 + i * 79 + _noise(i, 353) * 18, 255 + i % 2 * 3)
		var shape := PackedVector2Array([leaf + Vector2(-9, -1), leaf + Vector2(-3, -5), leaf + Vector2(7, -3), leaf + Vector2(10, 0), leaf + Vector2(3, 3), leaf + Vector2(-6, 2)])
		canvas.draw_colored_polygon(shape, Color("947e4d") if i % 2 else Color("87934e"))
		canvas.draw_line(leaf - Vector2(8, 0), leaf + Vector2(8, -1), Color("667147"), 1, false)
	# Dry twigs and small surface pebbles suggest the woodland above the cut.
	canvas.draw_polyline(PackedVector2Array([Vector2(107, 260), Vector2(126, 254), Vector2(145, 256)]), Color("796244"), 2.1, false)
	canvas.draw_line(Vector2(126, 254), Vector2(133, 249), Color("796244"), 1.2, true)

	# A fallen curled leaf and weathered twig are visible woodland landmarks.
	var fallen := PackedVector2Array([Vector2(80, 253), Vector2(94, 243), Vector2(115, 244), Vector2(128, 250), Vector2(115, 257), Vector2(94, 259)])
	canvas.draw_colored_polygon(fallen, Color("997543"))
	canvas.draw_polyline(PackedVector2Array([Vector2(82, 254), Vector2(104, 250), Vector2(126, 251)]), Color("c2a16a"), 1.0, false)
	for side in [-1, 1]:
		for j in 3:
			var start := Vector2(94 + j * 8, 252 - j % 2)
			canvas.draw_line(start, start + Vector2(6, side * 4), Color("785c36"), 1, false)
	canvas.draw_polyline(PackedVector2Array([Vector2(187, 260), Vector2(212, 253), Vector2(239, 255), Vector2(260, 251)]), Color("6b5235"), 4, true)
	canvas.draw_polyline(PackedVector2Array([Vector2(189, 258), Vector2(211, 251), Vector2(239, 253), Vector2(259, 249)]), Color("a58b58"), 1.4, true)
	for i in 3:
		var stem := Vector2(55 + i * 108, 265)
		canvas.draw_line(stem, stem + Vector2(1, -17), Color("566f3d"), 1.0, false)
		canvas.draw_colored_polygon(PackedVector2Array([stem + Vector2(0, -9), stem + Vector2(-9, -15), stem + Vector2(-7, -19), stem + Vector2(0, -13)]), Color("6d8548"))
		canvas.draw_colored_polygon(PackedVector2Array([stem + Vector2(1, -11), stem + Vector2(8, -18), stem + Vector2(11, -16), stem + Vector2(3, -9)]), Color("7e934e"))

# Dynamic resource crowns deliberately live outside the static raster cache.
# One visible piece corresponds to one remaining unit of the source's stock.
static func surface_visible_units(site: Dictionary) -> int:
	return clampi(int(ceil(float(site.get("remaining",0)))),0,int(ceil(float(site.get("capacity",1)))))

static func surface_plant(site: Dictionary) -> Dictionary:
	var id := int(site.id)
	var capacity := clampi(int(ceil(float(site.capacity))),1,64)
	var key := Vector2i(id,capacity)
	if _plant_cache.has(key):
		return _plant_cache[key]
	var pickup := Vector2(float(site.x),float(site.y))
	var base := Vector2(pickup.x,267)
	var pieces: Array[Dictionary] = []
	var branches: Array[PackedVector2Array] = []
	var bounds := Rect2(pickup-Vector2(45,40),Vector2(90,59))
	match str(site.kind):
		"leaf":
			var tree_index := 1 if id == 1 else 4
			var tree: Dictionary = trees()[tree_index]
			base = tree.base
			var crown := base+Vector2(0,-float(tree.height)+10)
			bounds = Rect2(base+Vector2(-61,-137),Vector2(122,139))
			branches.append(PackedVector2Array([base+Vector2(0,-35),base+Vector2(-12,-26),pickup+Vector2(0,2)]))
			# Keep an accessible low branch, then distribute harvestable leaf
			# clusters throughout the real tree canopy. An empty source is bare.
			pieces.append({"point":pickup+Vector2(0,-2),"seed":id*31})
			for j in range(1,capacity):
				var angle := j*2.39996
				var reach := sqrt(float(j)/maxf(1,capacity-1))
				var point := crown+Vector2(cos(angle)*38,sin(angle)*24)*reach
				pieces.append({"point":(point/PIXEL).round()*PIXEL,"seed":id*31+j})
				branches.append(PackedVector2Array([base+Vector2(0,-55),crown.lerp(point,0.5),point]))
		"berry":
			bounds = Rect2(base+Vector2(-36,-53),Vector2(72,54))
			for j in 5:
				branches.append(PackedVector2Array([base,base+Vector2(-24+j*12,-14),base+Vector2(-24+j*12,-37+(j%2)*6)]))
			for j in capacity:
				var angle := j*2.39996
				var point := base+Vector2(sin(angle)*27,-18-fposmod(j*13.0,24))
				if j == 0: point = pickup
				pieces.append({"point":point.round(),"seed":id*31+j})
		"fruit":
			bounds = Rect2(base+Vector2(-66,-20),Vector2(132,22))
			for j in capacity:
				pieces.append({"point":pickup+Vector2(-21+(j%4)*14,3-(j/4)*5),"seed":id*31+j})
		_:
			for j in 5:
				var tip := pickup+Vector2(-22+j*11,-3-(j%2)*5)
				branches.append(PackedVector2Array([base+Vector2(-14+j*7,0),tip]))
			for j in capacity:
				var stem := j%5
				var layer := j/5
				pieces.append({"point":pickup+Vector2(-22+stem*11+(1 if layer%2 else -1)*2,-3-(stem%2)*5-layer*2),"seed":id*31+j})
	var result := {"id":id,"kind":str(site.kind),"pickup":pickup,"base":base,"branches":branches,"pieces":pieces,"bounds":bounds}
	_plant_cache[key] = result
	return result
