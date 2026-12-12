extends SceneTree

var scene: Control
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func map_point(point: Vector2) -> Vector2:
	return scene.world_view.world_to_view(point) + Vector2(0, 196)

func modal_point(control: Control, dialog: Window) -> Vector2:
	return control.get_global_rect().get_center() + Vector2(dialog.position)

func pointer(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)

func move(point: Vector2, relative: Vector2 = Vector2.ZERO, dragging: bool = false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = relative
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if dragging else 0
	root.push_input(event, true)

func click(point: Vector2) -> void:
	move(point)
	pointer(point, true)
	pointer(point, false)
	await process_frame

func drag(from: Vector2, to: Vector2) -> void:
	move(from)
	pointer(from, true)
	var previous := from
	for i in range(1, 7):
		var point := from.lerp(to, i / 6.0)
		move(point, point - previous, true)
		previous = point
	pointer(to, false)
	await process_frame

func tap(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.index = 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

func choose_room(requested_kind: String) -> void:
	var index := Colony.ROOM_TYPES.find(requested_kind)+1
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

func assign_from_inspector(slot: int, ant_id: int) -> void:
	# Zoom back to a readable chamber before choosing its edge; at Overview
	# brood inspection targets deliberately cover most of a tiny room.
	scene.world_view.reset_camera()
	var center: Vector2 = scene.colony.room_center(slot)
	scene.world_view.camera.scroll.x = center.x - MapLayout.WORLD_LEFT - 240.0 / MapCamera.DEFAULT_ZOOM
	scene.map_scroll = center.y - MapLayout.WORLD_TOP - 200.0 / MapCamera.DEFAULT_ZOOM
	scene.world_view.camera.clamp_position()
	await click(map_point(scene.colony.room_center(slot) + Vector2(48, 0)))
	check(scene.inspector_kind == "room" and scene.inspector_id == slot, "Actual free room tap did not inspect its stable room ID")
	check(scene.assign_button.visible and not scene.assign_button.disabled, "Finished free room does not expose Assign ants")
	await click(modal_point(scene.assign_button, scene._inspector_dialog))
	check(scene._assignment_dialog.visible and not scene.map_input_allowed(), "Assign ants action did not open a modal roster")
	var checkbox: CheckBox = scene.assignment_checkboxes[ant_id]
	scene._assignment_scroll.ensure_control_visible(checkbox)
	await process_frame
	await process_frame
	await click(modal_point(checkbox, scene._assignment_dialog))
	check(scene.colony.assignment_manual and checkbox.button_pressed, "Roster checkbox did not activate manual assignment")
	check(int(scene.colony.agents[0].assigned_room) == slot, "Roster checkbox assigned another room or ant")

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
	c.brood.clear()
	c.lay_clock = 0
	c.workers = 6
	c.food = 100
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)
	c.set_work_priority("digging", 2)
	scene.reset_visuals()
	scene.update_actor_motion(0)
	await process_frame
	await choose_room("NURSERY_ROOM")
	var initial_x: float = scene.world_view.camera.scroll.x
	await drag(Vector2(150, 470), Vector2(450, 370))
	check(scene.world_view.camera.scroll.x < initial_x and c.rooms.is_empty(), "Left exploration did not pan or a drag built a chamber")
	var left_point := Vector2(-300, 650)
	var screen := map_point(left_point)
	move(screen)
	pointer(screen, true)
	await process_frame
	check(not scene.placement_preview.is_empty() and scene.placement_preview.valid and scene.placement_preview.center.distance_to(left_point) < 0.01, "Pressing left soil did not show a valid world-position preview")
	var route: PackedVector2Array = scene.placement_preview.get("path", PackedVector2Array())
	check(scene.placement_preview.get("source") == -1 and route.size() > 1 and route[0].is_equal_approx(c.room_center(-1)), "Draft lacks the route from the queen's chamber")
	check(scene.build_catalog_button.text == tr("DRAFT_ROOM_COST") % [tr("NURSERY_ROOM"), scene.room_cost_text("NURSERY_ROOM")], "Basic draft lacks its upfront cost")
	pointer(screen, false)
	await process_frame
	check(c.rooms.is_empty() and not scene.placement_preview.is_empty(), "Releasing a draft built without confirmation")
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	check(c.rooms.size() == 1 and c.room_center(int(c.rooms[0].slot)).distance_to(left_point) < 0.01, "Left free placement snapped to an old plot or was ignored")
	check(scene.placement_preview.is_empty(), "Released placement left a stale preview")
	var left_slot := int(c.rooms[0].slot)
	check(left_slot >= MapLayout.SLOT_COUNT and c.rooms[0].progress == 0, "Free placement reused a legacy ID or dug while paused")
	scene.paused = false
	scene.speed = 16
	for i in 4:
		scene._process(1.0 / 60.0)
	check(c.rooms[0].progress == 0 and not scene.world_view.work_effects_visible(), "Digging appeared before workers reached the new entrance")
	for i in 360:
		scene._process(1.0 / 60.0)
	check(c.rooms[0].progress > 0, "Autonomous workers never began the off-center chamber")
	scene.paused = true
	c.rooms[0].progress = 1
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)
	# Complete active soil trips before arranging the next placement fixture.
	for i in 200:
		c.tick_workers()
		if not c.agents.any(func(agent): return agent.phase == "spoil"):
			break
	check(not c.agents.any(func(agent): return agent.phase == "spoil"), "Fixture still had an active soil carrier")
	# The opposite side uses a real native touch after two horizontal drags.
	await choose_room("MINE_ROOM")
	for i in 2:
		await drag(Vector2(420, 400), Vector2(120, 400))
	await drag(Vector2(450, 500), Vector2(450, 300))
	var right_point := Vector2(700, 780)
	await tap(map_point(right_point))
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	check(c.rooms.size() == 2 and c.room_center(int(c.rooms[-1].slot)).distance_to(right_point) < 0.01, "Native right-side placement did not retain its chosen world position")
	var right_slot := int(c.rooms[-1].slot)
	c.room_at(right_slot).progress = 1
	# Invalid solid rock and the outer world wall both reject actual taps.
	var before := c.rooms.size()
	await tap(map_point(Vector2(854, 541)))
	check(c.rooms.size() == before and scene.labels.notice.text == tr("PLACE_ERROR_ROCK"), "Solid side rock accepted a new chamber or lost its reason")
	scene.world_view.camera.scroll.x = scene.world_view.camera.max_scroll().x
	var edge := Vector2(MapLayout.WORLD_RIGHT - 12, 780)
	await tap(map_point(edge))
	check(c.rooms.size() == before and scene.labels.notice.text == tr("PLACE_ERROR_BOUNDS"), "World wall accepted a room extending outside the map")
	# A sub-threshold finger wobble updates the preview's world point even
	# in Overview, where five screen pixels represent 25 world pixels.
	await choose_room("NURSERY_ROOM")
	await click(scene.overview_button.get_global_rect().get_center())
	var press_point := map_point(Vector2(-650, 500))
	var release_point := press_point + Vector2(5, 0)
	var expected_center: Vector2 = scene.world_view.view_to_world(release_point - Vector2(0, 196))
	var scroll_before: Vector2 = scene.world_view.camera.scroll
	move(press_point)
	pointer(press_point, true)
	move(release_point, Vector2(5, 0), true)
	await process_frame
	check(not scene.placement_preview.is_empty() and scene.placement_preview.valid and scene.placement_preview.center.distance_to(expected_center) < 0.01, "Small Overview finger motion left the preview at the old world position")
	pointer(release_point, false)
	await process_frame
	check(c.rooms.size() == before, "Overview release placed without confirmation")
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	check(c.rooms.size() == before + 1 and c.room_center(int(c.rooms[-1].slot)).distance_to(expected_center) < 0.01 and scene.world_view.camera.scroll.is_equal_approx(scroll_before), "Small Overview motion panned or built away from its preview")
	if c.rooms.size() == before + 1:
		check(c.request_removal(int(c.rooms[-1].slot)), "Could not clear the jitter regression's unstarted plan")
	# Real modal actions reserve one stable ant, then move its reservation.
	scene.select_tab("colony")
	await click(scene.overview_button.get_global_rect().get_center())
	scene.reset_visuals()
	scene.update_actor_motion(0)
	var ant_id := int(c.agents[0].id)
	await assign_from_inspector(left_slot, ant_id)
	var snapshot := c.snapshot()
	await tap(Vector2(8, 470))
	check(c.snapshot() == snapshot and scene.world_view._touches.is_empty(), "Native touch under assignment roster changed the map")
	scene._assignment_dialog.hide()
	await assign_from_inspector(right_slot, ant_id)
	scene._assignment_dialog.hide()
	check(c.agents.filter(func(agent): return int(agent.assigned_room) == left_slot).is_empty(), "Reassignment left the same ant reserved in two rooms")
	# The UI-selected mine assignment reaches the discovered deposit and returns
	# material through the model, rather than changing only a roster label.
	c.refresh_topology()
	scene.paused = false
	var carried := false
	for i in 900:
		scene._process(1.0 / 60.0)
		carried = carried or (c.agents[0].phase == "mining_return" and c.agents[0].cargo > 0)
	check(carried and (c.raw_protein > 0 or c.clay_stock > 0), "UI-assigned miner never carried and delivered actual material")
	scene.paused = true
	await click(Vector2(294, 845))
	check(scene.save_current() == OK, "Free room/manual assignment save failed")
	var restored := Colony.new()
	check(restored.load_game() and restored.assignment_manual and int(restored.agents[0].assigned_room) == right_slot and restored.room_center(left_slot) == left_point and restored.room_center(right_slot) == right_point, "Save/load lost free positions or manual reservations")
	await click(scene.assignment_mode_button.get_global_rect().get_center())
	check(not c.assignment_manual and int(c.agents[0].assigned_room) == right_slot, "Auto mode toggle erased the saved reservation or stayed manual")
	scene.free()
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS: real wide-map drags and left/right free placements, held preview, arrival before digging, rock/wall rejection, modal roster reassignment, actual mining delivery, mode toggle and position/reservation saves")
	quit(0 if failures == 0 else 1)

func _initialize() -> void:
	call_deferred("run")
