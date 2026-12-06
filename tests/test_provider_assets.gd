extends SceneTree

const Normalizer = preload("res://tools/normalize_provider_animation.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)

func verify_shared_alignment() -> void:
	# The same marked extremities move by one source pixel across two frames.
	# Independent tight crops would erase that motion and change the anchor.
	var source := Image.create(96,32,false,Image.FORMAT_RGBA8)
	source.fill(Color.TRANSPARENT)
	for i in 2:
		source.set_pixel(i*48+4+i,7,Color.BLACK)
		source.set_pixel(i*48+12+i,19,Color.WHITE)
	var imported := Normalizer.normalize_sheet(source,Vector2i(48,32),2,2)
	check(not imported.is_empty(),"Offline importer rejected a valid provider grid")
	if imported.is_empty():
		return
	var sheet: Image = imported.sheet
	var first := sheet.get_region(Rect2i(0,0,40,28))
	var second := sheet.get_region(Rect2i(40,0,40,28))
	check(second.get_used_rect().position-first.get_used_rect().position == Vector2i(1,0),"Per-frame cropping erased motion relative to the shared anchor")
	check(first.get_used_rect().size == second.get_used_rect().size,"Frame normalization independently resized the silhouette")
	check(Normalizer.normalize_sheet(source,Vector2i(48,32),3,2).is_empty(),"Importer guessed frames from a mismatched provider grid")

func verify_actual_assets() -> void:
	var props := NestRenderer.CHAMBER_PROPS.get_image()
	check(props.get_size() == Vector2i(96, 72), "Chamber art no longer matches the nine 32x24 atlas regions")
	var palette: Dictionary = {}
	var designs: Dictionary = {}
	for index in 9:
		var tile := props.get_region(Rect2i((index % 3) * 32, (index / 3) * 24, 32, 24))
		check(not tile.is_invisible() and tile.detect_alpha() != Image.ALPHA_NONE, "A chamber decoration is blank or lost its cutout")
		designs[tile.get_data().hex_encode().sha256_text()] = true
	for y in props.get_height():
		for x in props.get_width():
			var pixel := props.get_pixel(x, y)
			check(pixel.a == 0 or pixel.a == 1, "Chamber pixels acquired blurred alpha edges")
			if pixel.a > 0:
				palette[pixel.to_rgba32()] = true
	check(palette.size() <= 24 and designs.size() == 9, "Chamber sprites lost their shared palette or distinct material designs")
	var floor_props := EnvironmentArt.FOREST_FLOOR.get_image()
	check(floor_props.get_size() == Vector2i(96, 72), "Forest floor art no longer matches the nine 32x24 atlas regions")
	for index in 9:
		var tile := floor_props.get_region(Rect2i((index % 3) * 32, (index / 3) * 24, 32, 24))
		var bounds := tile.get_used_rect()
		check(bounds.has_area() and bounds.end.y == 22 and tile.detect_alpha() == Image.ALPHA_BIT,
			"A forest floor sprite is empty, floating above its baseline, or missing its hard pixel edges")
	var marker := NestRenderer.priority_marker()
	check(marker != null,"The actual Pixel Engine priority marker is missing")
	if marker != null:
		check(marker.get_size() == Vector2(32,32),"Pixel Engine marker was replaced by a guessed size")
		check(marker.get_image().detect_alpha() != Image.ALPHA_NONE,"Source marker lost its transparent cutout")
		check(marker == NestRenderer.priority_marker(),"Source marker texture is recreated during redraw")
	var entrance := NestRenderer.NEST_ENTRANCE.get_image()
	check(entrance.get_size() == Vector2i(24, 6) and entrance.detect_alpha() == Image.ALPHA_BIT and entrance.get_region(Rect2i(10, 0, 4, 6)).is_invisible(),
		"Entrance grains block the open center or lost their transparent pixel edges")
	check(PixelAnt.has_action("worker","dig"),"The actual SpriteCook digging sheet is missing or invalid")
	if not PixelAnt.has_action("worker","dig"):
		return
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PixelAnt.ACTION_CATALOG)).worker_dig
	var frames_ := PixelAnt.action_frames("worker","dig")
	var animation := PixelAnt.action_resource("worker","dig")
	check(frames_.size() == int(metadata.frame_count),"An imported animation dropped provider frames")
	check(animation != null and animation.get_frame_count("dig") == frames_.size(),"Godot SpriteFrames does not include the complete provider loop")
	check(is_equal_approx(animation.get_animation_speed("dig"),float(metadata.fps)) and animation.get_animation_loop("dig"),"Provider frame rate or loop behavior was lost")
	var hashes: Dictionary = {}
	var atlas: Texture2D = frames_[0].atlas
	for texture in frames_:
		check(texture is AtlasTexture and texture.atlas == atlas,"Imported frames allocate separate images instead of sharing their atlas")
		check(texture.get_size() == Vector2(40,28),"Provider frame no longer uses the same actor canvas")
		var pixels := texture.get_image()
		var used := pixels.get_used_rect()
		check(used.has_area() and used.position.x > 0 and used.position.y > 0 and used.end.x < 40 and used.end.y < 28,"Imported action contains a blank frame or clips its silhouette")
		var lateral := maxf(absf(float(used.position.y)-14),absf(float(used.end.y)-14))*NestRenderer.caste_scale("worker")
		check(lateral+AntMotion.LANE_WIDTH <= 8.5,"Imported legs leave the actual excavated passage")
		hashes[pixels.get_data().hex_encode().sha256_text()] = true
	check(hashes.size() > 1,"Provider animation is only a repeated still")
	for caste in Colony.CASTES:
		if caste == "worker":
			continue
		check(PixelAnt.action_frames(caste,"dig") == PixelAnt.caste_frames(caste),"Imported worker art erased a specialist's caste traits: "+caste)
	var still: Texture2D = frames_[PixelAnt.action_frame("worker","dig",7.0)]
	for i in 60:
		check(PixelAnt.action_frames("worker","dig")[PixelAnt.action_frame("worker","dig",7.0)] == still,"A paused redraw advanced the imported action or allocated a fresh texture")
	check(PixelAnt.action_resource("worker","dig") == animation,"Repeated draws rebuild SpriteFrames")
	check(PixelAnt.action_frame("worker","dig",0.0) != PixelAnt.action_frame("worker","dig",1.0/float(metadata.fps)),"Imported action does not advance at the provider frame rate")
	check(PixelAnt.frames().size() == PixelAnt.WALK_FRAMES+PixelAnt.IDLE_FRAMES,"Imported action replaced the original walk and idle gait set")

func verify_real_work_arrival() -> void:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.food = 30.0
	c.gather_priority = false
	c.workers = 1
	c.sync_agents()
	check(c.plan_room("NURSERY_ROOM",0),"Could not prepare the imported action's real excavation")
	var worker: Dictionary = c.agents[0]
	var motion := AntMotion.new()
	motion.update(c,c.agents,0,0)
	var approached := false
	var worked := false
	var delta := Colony.BASE_TEMPO/60.0
	for frame in int(ceil(120.0/delta)):
		c.lay_clock = 0.0
		c.advance(delta)
		motion.update(c,c.agents,c.elapsed+c.accumulator,delta)
		var pose: Dictionary = motion.poses[int(worker.id)]
		var action := NestRenderer.actor_action(worker,pose)
		if worker.phase == "digging" and float(worker.work_delay) > 0:
			approached = true
			check(action == "","Worker plays the digging clip while still travelling to work")
		if action == "dig":
			worked = true
			check(pose.working and pose.dirt and int(pose.work_key) == c.work_key(),"Digging clip is detached from the actual arrived excavation pose")
			var before := c.snapshot(false)
			var frozen := motion.poses.duplicate(true)
			motion.update(c,c.agents,c.elapsed+c.accumulator,0)
			check(motion.poses == frozen and c.snapshot(false) == before,"Pausing imported artwork changed a worker or the simulation")
			for caste in ["digger","miner","nurse","soldier"]:
				var specialist := worker.duplicate(true)
				specialist.caste = caste
				check(NestRenderer.actor_action(specialist,pose) == "","A specialist plays the generic worker clip")
			worker.phase = "nursing"
			check(NestRenderer.actor_action(worker,pose) == "","A reassigned worker keeps playing its digging clip")
			break
	check(approached and worked,"Real excavation never exercised both approach and imported digging")

func _initialize() -> void:
	verify_shared_alignment()
	verify_actual_assets()
	verify_real_work_arrival()
	if failures == 0:
		print("PASS: actual provider assets, shared atlas cache, complete transparent aligned loop, safe passage bounds, paused playback and arrived-worker-only excavation")
	quit(0 if failures == 0 else 1)
