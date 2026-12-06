extends SceneTree

var scene: Control
var failures := 0
const FREE_POINTS := [Vector2(50, 740), Vector2(250, 760), Vector2(450, 720), Vector2(20, 990), Vector2(240, 930), Vector2(460, 980), Vector2(0, 1230), Vector2(230, 1215), Vector2(480, 1190)]

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func pointer(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	event.global_position = point
	root.push_input(event, true)

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	pointer(point, true)
	pointer(point, false)
	await process_frame

func drag(from: Vector2, to: Vector2) -> void:
	pointer(from, true)
	var previous := from
	for i in range(1, 7):
		var point := from.lerp(to, i / 6.0)
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.relative = point - previous
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		previous = point
	pointer(to, false)
	await process_frame

func map_point(point: Vector2) -> Vector2:
	return scene.world_view.world_to_view(point) + Vector2(0, 196)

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
	scene.colony.fungus = 100
	scene.colony.food = scene.colony.food_capacity()
	await process_frame
	check(scene.world_view.clip_contents and scene.world_view.size == Vector2(480, 399), "Map viewport does not clip to its mobile bounds")
	check(scene.room_picker.item_count == Colony.ROOM_TYPES.size() + 2, "Every room type and passage tool must be selectable")
	check(scene.labels.BUILD_HINT.get_global_rect().end.x <= 456, "Build help overflows the mobile screen")
	# A drag cannot also place a room; subsequent taps use the scrolled world.
	scene.choose_room(4)
	scene._build_info_dialog.hide()
	for slot in 3:
		check(scene.colony.plan_room(Colony.ROOM_TYPES[slot], slot), "Could not seed parent plot")
		scene.colony.rooms[-1].progress = 1.0
	var before: int = scene.colony.rooms.size()
	await drag(Vector2(450, 550), Vector2(450, 250))
	check(is_equal_approx(scene.map_scroll, 300.0 / MapCamera.DEFAULT_ZOOM), "Dragging did not move the map by pointer distance")
	check(scene.colony.rooms.size() == before, "A map drag accidentally placed a room")
	for slot in range(3, 6):
		await click(map_point(FREE_POINTS[slot - 3]))
		await click(scene.confirm_placement_button.get_global_rect().get_center())
		check(scene.colony.rooms.size() == slot + 1, "Scrolled plot %d did not receive the tap" % slot)
		if scene.colony.rooms.size() == slot + 1:
			scene.colony.rooms[-1].progress = 1.0
	await drag(Vector2(450, 550), Vector2(450, 250))
	for slot in range(6, 9):
		await click(map_point(FREE_POINTS[slot - 3]))
		await click(scene.confirm_placement_button.get_global_rect().get_center())
		check(scene.colony.rooms.size() == slot + 1, "Deep plot %d did not receive the tap" % slot)
		if scene.colony.rooms.size() == slot + 1:
			scene.colony.rooms[-1].progress = 1.0
	await drag(Vector2(450, 550), Vector2(450, 250))
	check(is_equal_approx(scene.map_scroll, scene.world_view.camera.max_scroll().y), "Map did not clamp at the deepest level")
	for slot in range(9, MapLayout.SLOT_COUNT):
		await click(map_point(FREE_POINTS[slot - 3]))
		await click(scene.confirm_placement_button.get_global_rect().get_center())
		check(scene.colony.rooms.size() == slot + 1, "Woodland plot %d did not receive the tap" % slot)
	for i in 4:
		await drag(Vector2(450, 250), Vector2(450, 550))
	check(scene.map_scroll == 0, "Map did not clamp at the surface")
	# Footer speed controls cycle through every requested multiplier.
	var speed_control: Button
	for child in scene.get_children():
		if child is Button and child.position == Vector2(134, 823):
			speed_control = child
	check(speed_control != null, "Speed control missing")
	if speed_control != null:
		for expected in [2, 4, 8, 16, 1]:
			await click(speed_control.get_global_rect().get_center())
			check(scene.speed == expected, "Speed cycle skipped %d×" % expected)
			check(speed_control.text == tr("SPEED") % expected, "Speed button did not show the selected multiplier")
	# One real second at normal speed advances only a quarter simulation second.
	scene.paused = false
	scene.colony.accumulator = 0
	var elapsed: float = scene.colony.elapsed
	scene._process(0.5)
	scene._process(0.5)
	check(is_equal_approx(scene.colony.elapsed - elapsed, Colony.BASE_TEMPO), "Default pace did not slow to 0.25 simulation seconds per second")
	# The inspector follows a brood ID, keeps running, and reports current-speed ETA.
	scene.colony.chamber_ready = true
	scene.colony.founding_elapsed = Colony.FOUNDING_DURATION
	scene.colony.founding_progress = 1
	scene.colony.brood = [{"id": 91, "stage": 1, "age": 0.0}]
	scene.colony.next_brood_id = 92
	scene.choose_room(0)
	scene.select_tab("colony")
	await click(map_point(scene.world_view.brood_position(0)))
	check(scene.inspector_kind == "brood" and scene.inspector_id == 91, "Tapping a larva did not open its own inspector")
	check(scene._inspector_dialog.visible, "Brood inspector was not displayed")
	var text: String = scene._inspector_dialog.dialog_text
	check(text.contains("Pupation in:") and text.contains("Time to adult:"), "Larva inspector lacks development estimates")
	elapsed = scene.colony.elapsed
	for i in 8:
		scene._process(0.5)
	check(scene.colony.elapsed > elapsed, "Opening the inspector unexpectedly paused the colony")
	check(scene._inspector_dialog.dialog_text != text, "Brood ETA did not update while the inspector was visible")
	check(scene.inspector_id == 91, "Brood selection changed its stable ID")
	scene.paused = true
	scene._process(0.5)
	check(scene._inspector_dialog.dialog_text.contains("paused"), "Paused development still displays a countdown")
	scene._inspector_dialog.hide()
	# An inspector selection remains the same brood after another brood changes index.
	scene.colony.brood.push_front({"id": 90, "stage": 0, "age": 0.0})
	scene.refresh_inspector()
	check(scene._inspector_dialog.title.contains("#91") and scene._inspector_dialog.title.contains("Larva"), "Inspector followed array index instead of brood ID")
	# Worker details use the actor's visible position and stable identity.
	scene.colony.workers = 1
	scene.colony.sync_agents()
	scene.reset_visuals()
	scene.update_actor_motion(0)
	var worker_id: int = scene.colony.agents[0].id
	var worker_pose: Dictionary = scene.actor_motion.poses[worker_id]
	await click(map_point(worker_pose.position))
	check(scene.inspector_kind == "worker" and scene.inspector_id == worker_id, "Tapping a worker did not select that worker")
	check(scene._inspector_dialog.dialog_text.contains("Current task:"), "Worker inspector lacks its current activity")
	scene._inspector_dialog.hide()
	if failures == 0:
		print("PASS: mobile map drag/clamp, all twelve free position taps, all room choices, five speeds with matching labels, slower normal pace, live and paused brood ETA with stable selection")
	scene.free()
	quit(0 if failures == 0 else 1)
