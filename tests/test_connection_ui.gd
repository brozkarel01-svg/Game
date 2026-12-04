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
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await process_frame

func tap(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = point
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

func pick(index: int) -> void:
	await click(scene.build_catalog_button.get_global_rect().get_center())
	check(scene._build_catalog_dialog.visible, "Build catalog did not open from pointer input")
	if index == Colony.ROOM_TYPES.size()+1:
		await click(scene.catalog_connect_button.get_global_rect().get_center()+Vector2(scene._build_catalog_dialog.position))
	elif index == 0:
		await click(scene.catalog_inspect_button.get_global_rect().get_center()+Vector2(scene._build_catalog_dialog.position))
	else:
		var kind: String = Colony.ROOM_TYPES[index-1]
		var card: Button = scene.build_catalog_cards[kind]
		scene._build_catalog_scroll.ensure_control_visible(card)
		await process_frame
		await process_frame
		var explanation := ""
		for child in card.get_children():
			if child is Label: explanation += child.text
		check(explanation.contains(tr(kind+"_HELP")), "Build catalog hides its room purpose")
		await click(card.get_global_rect().get_center()+Vector2(scene._build_catalog_dialog.position))
	check(not scene._build_catalog_dialog.visible, "Catalog did not close after choosing a tool")

func map_point(point: Vector2) -> Vector2:
	return scene.world_view.world_to_view(point) + Vector2(0, 196)

func same_json_value(a: Variant, b: Variant) -> bool:
	# JSON numbers do not distinguish integer and float Variant storage. Keep
	# exact leaf values while comparing containers recursively across that seam.
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not same_json_value(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not same_json_value(a[i], b[i]):
				return false
		return true
	return a == b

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
	c.workers = 2
	c.food = 150
	c.lay_clock = 0
	c.gather_priority = false
	c.sync_agents()
	check(c.plan_room("NURSERY_ROOM", 0), "Could not set up the first chamber")
	c.room_at(0).progress = 1.0
	scene.reset_visuals()
	scene.update_actor_motion(0)
	await process_frame
	# Selecting an existing room makes a new adjacent chamber grow sideways.
	await pick(2)
	await click(map_point(scene.room_center(0)))
	check(scene.build_source == 0, "Finished-room tap did not select a building origin")
	await click(map_point(Vector2(320, 551)))
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	var right_slot := int(c.rooms[-1].slot)
	check(c.rooms.size() == 2 and c.room_parent(c.room_at(right_slot)) == 0, "New room ignored its lateral origin")
	check(c.room_at(right_slot).progress == 0, "Planning while paused started digging")
	check(scene.build_source == -2, "Successful placement left a stale selected origin")
	# Cancel that plan, then build a separate room to connect through a new passage.
	await click(scene.remove_button.get_global_rect().get_center())
	await click(map_point(Vector2(320, 551)))
	await click(map_point(Vector2(320, 551)))
	check(c.room_at(right_slot).is_empty(), "Unfinished lateral room could not be cancelled")
	await pick(2)
	await click(map_point(Vector2(320, 551)))
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	right_slot = int(c.rooms[-1].slot)
	check(c.room_parent(c.room_at(right_slot)) == -1, "Automatic top-room access should use the royal chamber")
	c.room_at(right_slot).progress = 1.0
	await pick(Colony.ROOM_TYPES.size() + 1)
	check(scene.connect_mode, "Connect rooms option did not activate")
	await click(map_point(scene.room_center(0)))
	check(scene.connection_source == 0, "Passage origin tap was ignored")
	await click(map_point(Vector2(320, 551)))
	check(c.connections.size() == 1 and c.connections[0].progress == 0, "Two finished-room taps did not queue a passage")
	check(scene.connection_source == -2, "Completed order left a stale passage origin")
	var midpoint := NestArt.point_along(c.connection_path(0, right_slot), 0.5)
	await click(scene.remove_button.get_global_rect().get_center())
	await click(map_point(midpoint))
	check(scene.removal_connection == Vector2i(0, right_slot), "Passage midpoint could not be selected for removal")
	await click(map_point(midpoint))
	check(c.connections.is_empty(), "Passage cancellation did not complete on the second tap")
	# Native touch uses the same connect flow; duplicate orders are rejected.
	await pick(Colony.ROOM_TYPES.size() + 1)
	await tap(map_point(scene.room_center(0)))
	await tap(map_point(Vector2(320, 551)))
	check(c.connections.size() == 1, "Native touch could not queue a passage")
	await click(map_point(scene.room_center(0)))
	await click(map_point(Vector2(320, 551)))
	check(c.connections.size() == 1 and scene.connection_source == 0, "A duplicate passage was silently accepted")
	scene.choose_room(0)
	scene.paused = false
	scene._process(0.5)
	scene._process(0.5)
	check(c.connections[0].progress == 0 and not scene.world_view.work_effects_visible(), "Excavation effects appeared before workers arrived")
	check(scene.save_current() == OK, "Mid-arrival save failed")
	var saved: Dictionary = c.snapshot()
	var restored := Colony.new()
	check(restored.load_game(), "Mid-arrival passage save could not be loaded")
	# Free-form routes introduce fractional path coordinates. Compare the exact
	# JSON representation written to disk, including every worker/job field.
	var persisted: Dictionary = JSON.parse_string(JSON.stringify(saved, "", true, true))
	check(same_json_value(restored.snapshot(), persisted), "Passage save changed the queued work or worker arrival")
	# The scene progresses the full job, with the real walking animation in step.
	for i in 4800:
		scene._process(1.0 / 60.0)
	check(c.connections[0].progress > 0, "Workers never began their passage after arriving")
	# Window-sized pointer coordinates must still hit the fixed game viewport.
	root.size = Vector2i(393, 852)
	await process_frame
	for expected in [true, false]:
		var window_point: Vector2 = root.get_final_transform() * scene.pause_button.get_global_rect().get_center()
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = window_point
			event.global_position = window_point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			root.push_input(event, false)
		await process_frame
		check(scene.paused == expected, "Phone-sized pointer coordinates missed the pause button")
	# Simulated graphics loss freezes and checkpoints without changing player pause.
	var elapsed: float = c.elapsed
	scene.graphics_interrupted()
	check(scene._graphics_interrupted and not scene.paused, "Graphics recovery overwrote the player's pause preference")
	scene._process(0.5)
	check(c.elapsed == elapsed, "A broken graphics frame kept simulating")
	var resumed := Colony.new()
	check(resumed.load_game() and not resumed.saved_paused, "Graphics checkpoint could not resume an unpaused colony")
	if failures == 0:
		print("PASS: lateral room origins, actual passage picker/mouse/touch and removal, paused planning, worker arrival before effects, mid-job save, graphics checkpoint freeze")
	scene.free()
	quit(0 if failures == 0 else 1)
