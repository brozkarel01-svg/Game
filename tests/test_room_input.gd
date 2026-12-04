extends SceneTree

# Dispatch through the viewport, including button hit-testing. Calling the
# handler directly would miss regressions in the Control input route.
var scene: Control
var failures := 0
const FREE_POINTS := [Vector2(-40, 551), Vector2(220, 551), Vector2(440, 551)]

func check(condition: bool, message: String) -> void:
	if not condition:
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

func map_point(point: Vector2) -> Vector2:
	return scene.world_view.world_to_view(point) + Vector2(0, 196)

func _initialize() -> void:
	call_deferred("run")

func tap(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = point
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

func choose_room(index: int) -> void:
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

func run() -> void:
	root.size = Vector2i(480, 900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.paused = true
	await process_frame
	# Every option in the expanded picker is reachable through actual input.
	for index in range(4, Colony.ROOM_TYPES.size() + 1):
		await choose_room(index)
		check(scene.selected_room == Colony.ROOM_TYPES[index - 1], "New room picker option %d could not be selected" % index)
	await choose_room(Colony.ROOM_TYPES.size() + 1)
	check(scene.connect_mode and scene.selected_room == "", "Passage tool could not be selected from the real picker")
	var placed_slots: Array[int] = []
	# Every type selector and free soil position receives actual pointer events.
	for slot in 3:
		await choose_room(slot + 1)
		check(scene.selected_room == Colony.ROOM_TYPES[slot], "Room type button %d did not select its own type" % slot)
		await click(map_point(FREE_POINTS[slot]))
		await click(scene.confirm_placement_button.get_global_rect().get_center())
		check(scene.colony.rooms.size() == slot + 1, "Plot %d ignored pointer input" % slot)
		if scene.colony.rooms.size() == slot + 1:
			placed_slots.append(int(scene.colony.rooms[slot].slot))
			check(scene.colony.room_center(placed_slots[-1]).is_equal_approx(FREE_POINTS[slot]), "Free chamber moved away from the tapped position")
			check(scene.colony.rooms[slot].kind == Colony.ROOM_TYPES[slot], "Wrong room type was placed")
	# An occupied plot cannot be silently replaced; outside clicks do nothing.
	await click(map_point(FREE_POINTS[2]))
	check(scene.colony.rooms.size() == 3, "Occupied plot created a duplicate")
	await click(Vector2(470, 600))
	check(scene.colony.rooms.size() == 3, "Outside click placed a room")
	# The loop must also allow the rock check to run after all plot misses.
	await click(map_point(EnvironmentArt.rocks()[0].center))
	check(scene.labels.notice.text == tr("PLACE_ERROR_ROCK"), "Rock feedback was unreachable")
	await click(scene.cancel_placement_button.get_global_rect().get_center())
	await click(scene.remove_button.position + scene.remove_button.size / 2)
	check(scene.remove_mode, "Remove mode button did not activate")
	await click(map_point(Vector2(240, 420)))
	check(scene.labels.notice.text == tr("ROYAL_PROTECTED"), "Queen chamber was not protected")
	check(scene.colony.rooms.size() == 3, "Queen hit removed a room")
	# Every plot supports the same two-tap cancellation flow, including the last.
	for slot in 3:
		await click(map_point(FREE_POINTS[slot]))
		check(scene.removal_slot == placed_slots[slot], "Removal could not select plot %d" % slot)
		await click(map_point(FREE_POINTS[slot]))
		check(scene.colony.rooms.size() == 2 - slot, "Removal could not cancel plot %d" % slot)
	# Re-selecting a type exits Remove mode and the freed right plot is reusable.
	await choose_room(1)
	check(not scene.remove_mode, "Type selection did not leave Remove mode")
	await click(map_point(FREE_POINTS[2]))
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	check(scene.colony.rooms.size() == 1 and scene.colony.room_center(int(scene.colony.rooms[0].slot)).is_equal_approx(FREE_POINTS[2]), "Freed right plot could not be reused")
	# Native touch goes through Input's touch-to-mouse bridge, as on a phone.
	scene.colony.rooms.clear()
	for slot in 3:
		await tap(map_point(FREE_POINTS[slot]))
		await click(scene.confirm_placement_button.get_global_rect().get_center())
		check(scene.colony.rooms.size() == slot + 1, "Native touch ignored plot %d" % slot)
	if failures == 0:
		print("PASS: viewport pointer and native touch on all plots, room picker options, occupied/outside/rock hits, protected queen, removal and plot reuse")
	scene.free()
	quit(0 if failures == 0 else 1)
