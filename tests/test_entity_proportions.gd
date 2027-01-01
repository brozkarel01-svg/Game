extends SceneTree

var failures := 0

class HaulHarness extends Control:
	var colony := Colony.new()
	var fraction := 0.75
	func visual_haul_progress() -> float:
		return fraction
	func visual_time() -> float:
		return 0.0

class RecordingRenderer extends NestRenderer:
	var bodies: Array = []
	func draw_spider_body(position_: Vector2, angle: float, dead: bool, body_scale: float, damaged: bool, compacted: float = 0.0) -> void:
		bodies.append({"position":position_,"angle":angle,"dead":dead,"scale":body_scale,"fold":compacted})

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func verify_whole_body_render() -> void:
	var harness := HaulHarness.new()
	var c: Colony = harness.colony
	c.carcass_remaining = 18.0
	c.carcass_position = Vector2(429,250)
	c.pending_carcasses = [{"amount":18.0,"x":470.0,"y":250.0,"cycle":2}]
	c.carcass_haul = {"serial":1,"phase":"moving","slot":0,"progress":0.5,"timer":2.0,"amount":18.0,"ids":[1,2],"path":[[240.0,551.0],[280.0,432.0],[340.0,269.0],[429.0,250.0]]}
	var before := c.snapshot(false)
	var renderer := RecordingRenderer.new()
	renderer.controller = harness
	renderer.draw_carcass_haul()
	renderer.draw_visitors()
	check(renderer.bodies.size() == 2,"Moving spider duplicated the original surface body or hid queued remains")
	if renderer.bodies.size() >= 2:
		var moving: Dictionary = renderer.bodies[0]
		check(Vector2(moving.position).distance_to(c.haul_position(harness.fraction)) <= 0.181,"Whole body ignored the same interpolated progress used by its escorts")
		check(is_equal_approx(float(moving.fold),1.0) and is_equal_approx(float(moving.scale),NestRenderer.HAUL_BODY_SCALE),"A moving spider did not tuck its legs before entering the tunnel")
		check(Vector2(renderer.bodies[1].position) == Vector2(470,250),"Queued remains moved along with the active team")
	check(c.snapshot(false) == before,"Drawing a shared carcass changed saved biomass, progress or team membership")
	c.carcass_haul.clear()
	renderer.bodies.clear()
	renderer.draw_visitors()
	check(renderer.bodies.size() == 2,"Unclaimed remains disappeared before a processing team was allowed to collect them")
	c.carcass_remaining = 0
	renderer.bodies.clear()
	renderer.draw_visitors()
	check(renderer.bodies.size() == 1,"A delivered body was still drawn on the surface")
	renderer.free()
	harness.free()

func _initialize() -> void:
	var worker_width := 0.0
	for caste in Colony.CASTES:
		for texture in PixelAnt.caste_frames(caste):
			var used := texture.get_image().get_used_rect()
			var lateral := maxf(absf(float(used.position.y)-14),absf(float(used.end.y)-14))*NestRenderer.caste_scale(caste)
			check(lateral+AntMotion.LANE_WIDTH <= 8.5,"Animated legs and passing lane leave the common excavated passage: "+caste)
			if caste == "worker":
				worker_width = maxf(worker_width,used.size.x*NestRenderer.caste_scale(caste))
	var queen := PixelAnt.frames(true)[0].get_image().get_used_rect()
	check(queen.size.x*NestRenderer.QUEEN_SCALE > worker_width*2,"Queen silhouette is not distinct from workers at the same map scale")
	var royal := NestArt.royal_outline()
	for corner in [queen.position,Vector2i(queen.end.x,queen.position.y),queen.end,Vector2i(queen.position.x,queen.end.y)]:
		var point := Vector2(218,421)+(Vector2(corner)-Vector2(20,14))*NestRenderer.QUEEN_SCALE
		check(Geometry2D.is_point_in_polygon(point,royal),"The larger resting Queen leaves her actual chamber floor")
	var egg_length := 7.6*float(NestRenderer.BROOD_SCALES[0])
	var pupa_length := 11.0*float(NestRenderer.BROOD_SCALES[2])
	check(egg_length < pupa_length and pupa_length < worker_width,"Brood does not develop from a small egg into a worker-sized pupa")
	var widest := 9.0 # Actual spider abdomen radius before drawing scale.
	var unfolded := 0.0
	for side in [-1,1]:
		for leg in 4:
			for point in NestRenderer.spider_leg_points(leg,side,true,0,1.0):
				widest = maxf(widest,absf(point.y)+1.7)
			for point in NestRenderer.spider_leg_points(leg,side,true):
				unfolded = maxf(unfolded,absf(point.y)+1.7)
	check(widest*NestRenderer.HAUL_BODY_SCALE <= 8.5,"Whole transported spider cannot fit the narrow tunnel even with tucked legs")
	check(widest < unfolded,"The transported carcass does not visibly tuck its legs")
	check(NestRenderer.spider_leg_points(0,1,false,0) != NestRenderer.spider_leg_points(0,1,false,0.5),"Living spider stride was lost while adding its folded hauling pose")
	verify_whole_body_render()
	if failures == 0:
		print("PASS: every caste animation fits its passing lane, Queen remains distinct and inside her chamber, smaller brood develops proportionally, and folded whole-spider geometry fits the real narrow passage")
	quit(0 if failures == 0 else 1)
