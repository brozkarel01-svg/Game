extends SceneTree

var scene: Control
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame

func touch(point: Vector2, pressed: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	event.index = index
	Input.parse_input_event(event)
	await process_frame

func select_priority(role: String, level: int) -> void:
	var picker: OptionButton = scene.priority_pickers[role]
	await click(picker.get_global_rect().get_center() + Vector2(scene._priorities_dialog.position))
	var popup := picker.get_popup()
	check(popup.visible, "Priority picker did not open for " + role)
	if not popup.visible:
		return
	popup.set_focused_item(level)
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame

func map_point(world_point: Vector2) -> Vector2:
	return scene.world_view.world_to_view(world_point) + Vector2(0, 196)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(480, 900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	var c: Colony = scene.colony
	c.advance(Colony.FOUNDING_DURATION)
	c.workers = 12
	c.food = 100.0
	c.sync_agents()
	for slot in 3:
		check(c.plan_room(Colony.ROOM_TYPES[slot], slot), "Could not seed finished room")
		c.room_at(slot).progress = 1.0
	scene.reset_visuals()
	scene.update_actor_motion(0)
	await process_frame
	# Priorities are actual independent controls, with live allocation counts.
	scene.select_tab("colony")
	await click(scene.priorities_button.get_global_rect().get_center())
	check(scene._priorities_dialog.visible and not scene.map_input_allowed(), "Priorities dialog did not reserve map input")
	for role in Colony.WORK_ROLES:
		await select_priority(role, 2)
		check(c.work_priority(role) == 2, "A priority picker changed another role instead of " + role)
	for role in Colony.WORK_ROLES:
		check(c.work_priority(role) == 2, "Independent priority selection was overwritten: " + role)
	await select_priority("foraging", 0)
	check(not c.gather_priority and c.work_priority("foraging") == 0, "Foraging Off did not match the master switch")
	await select_priority("foraging", 1)
	check(c.gather_priority and c.work_priority("foraging") == 1, "Foraging Normal did not enable the master switch")
	# A dialog does not itself pause the colony; changed counts are displayed.
	scene.paused = false
	var elapsed: float = c.elapsed
	for i in 16:
		scene._process(0.5)
	check(c.elapsed > elapsed, "The priorities dialog unexpectedly paused the colony")
	var counts := c.role_counts()
	for role in Colony.WORK_ROLES:
		check(scene.priority_counts[role].text == tr("ASSIGNED_COUNT") % int(counts.get(role, 0)), "Priority allocation count was stale for " + role)
	check(scene.save_current() == OK, "Saving selected priorities failed")
	var restored := Colony.new()
	check(restored.load_game(), "Priority save could not be loaded")
	for role in Colony.WORK_ROLES:
		check(restored.work_priority(role) == c.work_priority(role), "Priority did not survive save/load")
	# A touch on the map beneath the dialog cannot become a build instruction.
	scene.selected_room = "REFUSE_ROOM"
	var before: int = c.rooms.size()
	await touch(Vector2(88, 550), true)
	await touch(Vector2(88, 550), false)
	check(c.rooms.size() == before, "Touching beneath the priorities dialog placed a room")
	scene._priorities_dialog.hide()
	scene.paused = true
	scene.select_tab("build")
	# Header buttons work, and zoomed map taps still refer to the correct world.
	await click(scene.zoom_in_button.get_global_rect().get_center())
	check(scene.world_view.view_zoom() > MapCamera.DEFAULT_ZOOM, "Zoom-in header control did not magnify the map")
	await click(scene.overview_button.get_global_rect().get_center())
	check(is_equal_approx(scene.world_view.view_zoom(), MapCamera.MIN_ZOOM), "Overview control did not fit the whole map")
	scene.choose_room(4)
	scene._build_info_dialog.hide()
	var target := map_point(scene.room_center(3))
	await click(target)
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	check(c.rooms.size() == 4 and c.rooms[-1].kind == "PROCESSING_ROOM" and c.room_center(int(c.rooms[-1].slot)).is_equal_approx(MapLayout.room_center(3)), "Overview map tap placed the wrong room")
	scene.world_view.reset_camera()
	check(is_equal_approx(scene.world_view.view_zoom(), MapCamera.DEFAULT_ZOOM) and scene.map_scroll == 0, "Reset camera did not restore the original mobile view")
	# Details reflect actual room inventory and brood-care work, not raw IDs.
	scene.open_inspector("room", 1)
	check(scene._inspector_dialog.dialog_text.contains("Colony food:") and scene._inspector_dialog.dialog_text.contains("Workers present:"), "Room inspector lacks capacity or activity details")
	scene._inspector_dialog.hide()
	scene.open_inspector("worker", int(c.agents[0].id))
	check(scene._inspector_dialog.dialog_text.contains("Current task:"), "Worker inspector did not describe its task")
	scene._inspector_dialog.hide()
	if failures == 0:
		print("PASS: independent actual priority pickers, foraging coherence, live work counts, priority saves, modal touch safety, overview/zoom controls, transformed map taps and richer room/worker details")
	scene.free()
	quit(0 if failures == 0 else 1)
