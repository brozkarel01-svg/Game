extends SceneTree

var scene: Control
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
	await process_frame

func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = 0
	event.pressed = down
	Input.parse_input_event(event)
	await process_frame

func policy_point(level: int) -> Vector2:
	return scene.surface_priority_buttons[level].get_global_rect().get_center()+Vector2(scene._inspector_dialog.position)

func run() -> void:
	root.size = Vector2i(480,900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	scene.colony.advance(Colony.FOUNDING_DURATION)
	scene.world_view.fit_world()
	scene._process(0)
	await process_frame
	# The existing Inspect tool opens a plant's own stock and policy controls.
	var source: Vector2 = scene.world_view.world_to_view(scene.colony.surface_site_position(1))+Vector2(0,196)
	await touch(source,true)
	await touch(source,false)
	check(scene.inspector_kind == "surface" and scene.inspector_id == 1 and scene._surface_policy_panel.visible,"Plant tap did not open its own source controls")
	check(not scene.map_input_allowed() and not scene._inspector_dialog.get_label().visible,"Surface controls did not reserve modal input")
	check(scene._surface_policy_summary.text.contains("14.0") and scene._surface_policy_title.text.contains(tr("SURFACE_POLICY_1")),"Initial stock or Normal state is missing")
	for button in scene.surface_priority_buttons.values():
		check(button.get_global_rect().size.y >= 44,"Source choice is too small for a phone")
	await click(policy_point(2))
	check(scene.colony.surface_priority(1) == 2 and scene.surface_priority_buttons[2].button_pressed,"Priority click did not update the selected source")
	check(scene.colony.surface_priority(0) == 1 and scene._surface_policy_hint.text.contains("Normal"),"Priority changed another source or omitted fallback guidance")
	var restored := Colony.new()
	check(restored.load_game() and restored.surface_priority(1) == 2,"Priority was not saved by the real UI action")
	var count: int = scene.colony.rooms.size()
	await touch(Vector2(120,450),true)
	await touch(Vector2(120,450),false)
	check(scene.colony.rooms.size() == count and scene.world_view._touches.is_empty(),"Source modal leaked a touch into map planning")
	# Reusing the inspector must not keep a callback bound to the former plant.
	scene.open_inspector("surface",0)
	await process_frame
	await touch(policy_point(0),true)
	await touch(policy_point(0),false)
	check(scene.colony.surface_priority(0) == 0 and scene.colony.surface_priority(1) == 2,"Source switch changed the previous plant")
	check(scene._surface_policy_title.text.contains(tr("SURFACE_POLICY_0")) and scene._surface_policy_hint.text.contains("delivery"),"Rest does not explain active trips")
	scene.colony.surface_sites[0].remaining = 0.0
	scene.colony.surface_sites[0].regrow_clock = Colony.SITE_REGROW_DELAY
	scene._process(0)
	check(scene._surface_policy_summary.text.contains(tr("SURFACE_WAIT").split("%")[0]),"Empty resting source lost its live regrowth information")
	await click(policy_point(1))
	check(scene.colony.surface_priority(0) == 1 and scene._surface_policy_title.text.contains(tr("SURFACE_POLICY_1")),"Normal did not restore collection policy")
	check(scene.colony.surface_priority(1) == 2,"Changing Normal reset a different resource")
	scene.open_inspector("currency",0)
	await process_frame
	check(not scene._surface_policy_panel.visible and scene._inspector_dialog.get_label().visible,"Source controls leaked into a different inspector")
	scene.choose_surface_priority(0)
	check(scene.colony.surface_priority(0) == 1,"A stale source callback changed policy while inspecting another topic")
	# A harvesting ant must not cover the visible plant caption or policy badge.
	scene._inspector_dialog.hide()
	scene.world_view.reset_camera()
	scene.colony.workers = 1
	scene.colony.sync_agents()
	var collector: Dictionary = scene.colony.agents[0]
	collector.phase = "collect"
	collector.forage_site = 1
	collector.travel = 1.0
	scene.reset_visuals()
	scene.update_actor_motion(0)
	var pickup: Vector2 = scene.colony.surface_site_position(1)
	scene.actor_motion.poses[int(collector.id)].position = pickup
	await process_frame
	var caption := pickup+Vector2(0,-12)
	check(NestRenderer.surface_caption_rect(scene.colony.surface_site_at(1)).has_point(caption) and caption.distance_to(pickup) < 18.0/scene.world_view.view_zoom(),"Busy-source caption test did not overlap the ant's hit radius")
	var caption_point: Vector2 = scene.world_view.world_to_view(caption)+Vector2(0,196)
	await touch(caption_point,true)
	await touch(caption_point,false)
	check(scene.inspector_kind == "surface" and scene.inspector_id == 1 and scene._surface_policy_panel.visible,"A harvesting ant covered the source caption controls")
	scene._inspector_dialog.hide()
	await process_frame
	var marker := pickup+Vector2(NestRenderer.SOURCE_MARKER_X,NestRenderer.surface_label_y(scene.colony.surface_site_at(1))-8)
	var marker_point: Vector2 = scene.world_view.world_to_view(marker)+Vector2(0,196)
	await click(marker_point)
	check(scene._inspector_dialog.visible and scene.inspector_kind == "surface" and scene.inspector_id == 1,"Priority marker tap did not open the busy source")
	scene._inspector_dialog.hide()
	await process_frame
	var collector_point: Vector2 = scene.world_view.world_to_view(pickup)+Vector2(0,196)
	await touch(collector_point,true)
	await touch(collector_point,false)
	check(scene._inspector_dialog.visible and scene.inspector_kind == "worker" and scene.inspector_id == int(collector.id),"Source caption access prevented selecting an ant at the pickup point")
	scene._inspector_dialog.hide()
	var rain_id := Colony.RAIN_SEED_SITE_ID
	var rain_pickup := Colony.RAIN_SEED_POSITION
	var rain_caption := rain_pickup + Vector2(0,30)
	check(not scene.inspect_at(rain_pickup) and not scene.inspect_at(rain_caption),"Dormant rain seeds intercepted a map tap")
	# Keep the fixed spider schedule through the rain crossover being tested.
	scene.colony.encounter_from = 2
	scene.colony.elapsed = Colony.RAIN_START + Colony.RAIN_SEED_START_AGE - Colony.STEP
	scene.colony.advance(Colony.STEP)
	scene._process(0)
	check(scene.labels.status.text in [tr("SPIDER_WARNING"),tr("SPIDER_SHELTER_WARNING")],"Washed-up seeds hid the spider warning")
	scene.colony.elapsed += Colony.DANGER_WARNING + Colony.DANGER_DURATION
	scene._process(0)
	check(scene.labels.status.text == tr("RAIN_SEED_NOTICE"),"Washed-up seeds did not appear in the status")
	check(scene.inspect_at(rain_caption) and scene.inspector_id == rain_id,"Washed-up seed caption did not open the inspector")
	check(scene._inspector_dialog.title == tr("RAIN_SEED_SITE") and scene._surface_policy_panel.visible,"Temporary plant omitted its own title or supply controls")
	var rain_site: Dictionary = scene.colony.surface_site_at(rain_id)
	var stock := tr("SURFACE_DETAILS") % [float(rain_site.remaining),float(rain_site.capacity)]
	var expiry := tr("RAIN_SEED_EXPIRES") % scene.eta_text(scene.colony.rain_seed_time_remaining())
	check(scene._surface_policy_summary.text == stock+"\n"+expiry,"Temporary plant lost its stock or expiry estimate")
	await process_frame
	await click(policy_point(2))
	check(scene.colony.surface_priority(rain_id) == 2 and scene.surface_priority_buttons[2].button_pressed,"Temporary plant ignored its priority control")
	scene.colony.elapsed = Colony.RAIN_START + Colony.RAIN_SEED_END_AGE - Colony.STEP
	scene.colony.advance(Colony.STEP)
	scene._process(0)
	check(not scene._surface_policy_panel.visible and scene._inspector_dialog.get_label().visible,"Expired temporary plant kept unusable policy controls")
	check(scene._inspector_dialog.dialog_text == tr("RAIN_SEED_GONE"),"Expired temporary plant displayed a regrowth estimate")
	# A label pushed inward from a screen edge must still select its source.
	var view: WorldView = scene.world_view
	for zoom in [MapCamera.DEFAULT_ZOOM, MapCamera.MAX_ZOOM]:
		view.camera.zoom = zoom
		view._captions.clear()
		var anchor := view.view_to_world(Vector2(478, 150))
		view.draw_map_caption(anchor, "Seeds", 15, 130, 0)
		view.draw_map_caption(anchor, "Berries", 15, 130, 1)
		check(view._captions.size() == 1, "Overlapping map labels at the edge")
		var label: Dictionary = view._captions.front()
		check(label.size == 15 and Rect2(Vector2.ZERO, view.size).encloses(label.plate), "Zoom scaled or cropped the label")
		check(view.source_caption_at(view.view_to_world(label.plate.position + Vector2(4, 4))) == 0, "Inward label lost its touch target")
	scene.free()
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS: plant and marker taps, saved source policies, stock and regrowth, temporary rain status/expiry, modal safety and separate ant selection")
	quit(0 if failures == 0 else 1)

func _initialize() -> void:
	call_deferred("run")
