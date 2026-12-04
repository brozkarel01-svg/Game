extends SceneTree
var failures := 0
var scene: Control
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
	event.index = 0
	event.pressed = down
	event.position = point
	Input.parse_input_event(event)
	await process_frame
func run() -> void:
	root.size = Vector2i(480,900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	scene.colony.advance(Colony.FOUNDING_DURATION)
	scene._process(0)
	await process_frame
	check(scene.fungus_button.text.contains("12"),"Starting currency is not visible")
	await click(scene.help_button.get_global_rect().get_center())
	await process_frame
	check(scene._guide_dialog.visible and not scene.map_input_allowed(),"Help did not open or reserve touch input")
	check(scene._guide_scroll.get_v_scroll_bar().max_value > 540,"Long field guide cannot be scrolled")
	var count: int = scene.colony.rooms.size()
	await touch(Vector2(100,450),true)
	await touch(Vector2(100,450),false)
	check(scene.colony.rooms.size() == count and scene.world_view._touches.is_empty(),"Help leaked touches into construction")
	scene._guide_dialog.hide()
	await click(scene.fungus_button.get_global_rect().get_center())
	check(scene._inspector_dialog.visible and scene._inspector_dialog.dialog_text.contains("2 plant"),"Currency explanation is missing its production rule")
	scene._inspector_dialog.hide()
	await click(Vector2(385,154))
	check(scene._inspector_dialog.visible and scene._inspector_dialog.dialog_text.contains("Clay"),"Food/material card has no usable explanation")
	scene._inspector_dialog.hide()
	scene.choose_room(1)
	check(scene._build_info_dialog.visible and scene._build_info_dialog.dialog_text.contains("fungus"),"Room selection lacks purpose and price")
	scene._build_info_dialog.hide()
	scene.map_scroll = 257.2941
	scene.world_view.camera.scroll.x = 537.6471
	var local: Vector2 = scene.world_view.world_to_view(Vector2(-140,620))
	var screen: Vector2 = local+Vector2(0,196)
	var initial: int = scene.colony.fungus
	await touch(screen,true)
	check(not scene.placement_preview.is_empty() and scene.colony.fungus == initial,"Held preview charged currency")
	await touch(screen,false)
	check(scene.colony.rooms.size() == count and scene.colony.fungus == initial,"Draft release paid without confirmation")
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	scene._process(0)
	check(scene.colony.rooms.size() == count+1 and scene.colony.fungus == initial-2,"Actual soil tap did not pay for exactly one chamber")
	check(scene.fungus_button.text.contains(str(initial-2)),"Wallet did not refresh after construction")
	scene.colony.fungus = 0
	scene._process(0)
	check(scene.colony.room_fungus_cost("FUNGUS_FARM") == 0,"Currency recovery farm requires unavailable currency")
	check(scene.room_picker.get_item_text(Colony.ROOM_TYPES.find("FUNGUS_FARM")+1).contains("0 fungus"),"Build menu hides farm cost")
	scene.open_inspector("surface",1)
	check(scene._inspector_dialog.dialog_text.contains("14.0"),"Surface stock inspector is missing actual remaining food")
	scene.free()
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS: actual help/wallet/material taps, scrollable explanations, modal touch safety, free-placement cost preview/commit and live surface inspection")
	quit(0 if failures == 0 else 1)
func _initialize() -> void:
	call_deferred("run")
