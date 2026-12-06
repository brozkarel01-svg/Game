extends SceneTree
var scene: Control
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point; move.global_position = point
	root.push_input(move,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point; e.global_position = point
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
		root.push_input(e,true)
	await process_frame
func touch(point: Vector2, down: bool, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = point; e.index = index; e.pressed = down
	Input.parse_input_event(e)
	await process_frame
func drag(from: Vector2, to: Vector2, index: int = 0) -> void:
	await touch(from,true,index)
	var previous := from
	for i in range(1,7):
		var next := from.lerp(to,i/6.0)
		var e := InputEventScreenDrag.new()
		e.position = next; e.relative = next-previous; e.index = index
		Input.parse_input_event(e)
		previous = next
		await process_frame
	await touch(to,false,index)
func screen(world: Vector2) -> Vector2:
	return scene.world_view.world_to_view(world)+Vector2(0,196)
func select_room() -> void:
	scene.choose_room(1)
	await process_frame
	check(scene._build_info_dialog.visible and not scene.map_input_allowed(),"Room selection did not explain its purpose before placement")
	check(scene._build_info_dialog.dialog_text.contains(tr("NURSERY_ROOM_HELP")) and scene._build_info_dialog.dialog_text.contains("2 fungus"),"Chamber purpose or build price missing")
	await touch(Vector2(100,450),true); await touch(Vector2(100,450),false)
	check(scene.placement_preview.is_empty() and scene.colony.rooms.is_empty(),"Room explanation leaked touch into planning")
	await click(scene._build_info_dialog.get_ok_button().get_global_rect().get_center()+Vector2(scene._build_info_dialog.position))
func run() -> void:
	root.size = Vector2i(480,900); root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false; root.add_child(scene)
	scene.set_process(false); scene.paused = true
	scene.colony.advance(Colony.FOUNDING_DURATION)
	scene.world_view.fit_world()
	await process_frame
	await select_room()
	var first := Vector2(-300,650)
	var second := Vector2(-420,700)
	var wallet: int = scene.colony.fungus
	await touch(screen(first),true); await touch(screen(first),false)
	check(scene.colony.rooms.is_empty() and scene.colony.fungus == wallet and scene.placement_preview.center.distance_to(first) < 0.01,"Tap committed or charged for a draft")
	check(scene.confirm_placement_button.visible and scene.cancel_placement_button.visible,"Draft actions are missing")
	var scroll: Vector2 = scene.world_view.camera.scroll
	await drag(screen(first),screen(second))
	check(scene.placement_preview.center.distance_to(second) < 0.01 and scene.world_view.camera.scroll.is_equal_approx(scroll),"Finger drag panned instead of repositioning the draft")
	check(scene.colony.rooms.is_empty() and scene.colony.fungus == wallet,"Dragging committed a draft")
	# Zooming must preserve world coordinates and the uncommitted draft.
	await click(scene.zoom_in_button.get_global_rect().get_center())
	check(not scene.placement_preview.is_empty() and scene.placement_preview.center.distance_to(second) < 0.01,"Zoom discarded or moved the draft")
	var zoomed: Vector2 = scene.world_view.camera.scroll
	await drag(Vector2(450,500),Vector2(390,450))
	check(not scene.world_view.camera.scroll.is_equal_approx(zoomed) and scene.placement_preview.center.distance_to(second) < 0.01,"Dragging away from draft did not pan independently")
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	check(scene.colony.rooms.size() == 1 and scene.colony.room_center(int(scene.colony.rooms[0].slot)).distance_to(second) < 0.01 and scene.colony.fungus == wallet-2,"Confirm did not build at the adjusted world position exactly once")
	check(not scene.confirm_placement() and scene.colony.fungus == wallet-2,"Repeated confirm duplicated a plan or price")
	# Confirmation validates the current wallet rather than stale green preview.
	var third := Vector2(700,780)
	scene.world_view.fit_world()
	await touch(screen(third),true); await touch(screen(third),false)
	scene.colony.fungus = 0
	check(not scene.confirm_placement() and scene.colony.rooms.size() == 1 and scene.colony.fungus == 0,"Stale affordable preview spent an empty wallet")
	check(scene.confirm_placement_button.disabled,"Unaffordable draft still offers confirmation")
	await click(scene.cancel_placement_button.get_global_rect().get_center())
	check(scene.placement_preview.is_empty() and scene.colony.fungus == 0,"Cancel retained a draft or charged currency")
	scene.colony.fungus = 10
	var rock: Vector2 = EnvironmentArt.rocks()[0].center
	await touch(screen(rock),true); await touch(screen(rock),false)
	check(not scene.placement_preview.valid and not scene.confirm_placement() and scene.colony.fungus == 10,"Invalid rocky draft confirmed without a Miner")
	scene.open_settings()
	check(scene.placement_preview.is_empty() and scene.world_view._touches.is_empty(),"Opening a modal left an active construction drag")
	scene._settings_dialog.hide()
	await touch(screen(third),true); await touch(screen(third),false)
	scene.select_tab("colony")
	check(scene.placement_preview.is_empty() and not scene.confirm_placement_button.visible,"Changing tabs left an active draft")
	scene.select_tab("build")
	scene.choose_room(Colony.ROOM_TYPES.find("REARING_ROOM") + 1, false)
	var reserves: float = scene.colony.food
	scene.colony.food = 6.0
	scene.update_placement_preview(third)
	check(scene.placement_preview.valid and scene.build_catalog_button.text.contains("6 food")
		and scene.build_catalog_button.text.contains("1.8"), "Draft price or upkeep was missing at the exact cost threshold")
	scene.colony.food = 5.9
	scene._process(0)
	check(scene.placement_preview.error == "food" and scene.confirm_placement_button.disabled,
		"A food drop did not invalidate the open draft")
	scene.colony.food = reserves
	scene._process(0)
	check(scene.placement_preview.valid and not scene.confirm_placement_button.disabled,
		"Replenishing food did not make the open draft affordable")
	scene.select_tab("colony")
	# The added sixth caste remains reachable inside the existing scroll area.
	check(scene.colony.plan_room("REARING_ROOM",0),"Could not prepare specialist UI")
	scene.colony.room_at(0).progress = 1
	scene.open_brood()
	await process_frame
	check(scene.caste_buttons.has("miner"),"Sixth caste is absent from Brood")
	var miner: Button = scene.caste_buttons.miner
	scene._brood_scroll.ensure_control_visible(miner)
	await process_frame
	await process_frame
	check(scene._brood_scroll.get_global_rect().end.y < scene._brood_dialog.size.y-44,"Caste list overlaps dialog footer")
	await click(miner.get_global_rect().get_center()+Vector2(scene._brood_dialog.position))
	check(scene.colony.selected_brood_caste == "miner","Scrolled Miner card could not be selected")
	scene.free()
	await create_timer(0.12).timeout
	if failures == 0: print("PASS: room purposes before construction, persistent movable native-touch drafts, independent pan/zoom, explicit one-time confirmation, current-wallet validation, invalid/cancel safety and modal/tab cancellation")
	quit(0 if failures == 0 else 1)
func _initialize() -> void:
	call_deferred("run")
