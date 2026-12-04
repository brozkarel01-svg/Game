extends SceneTree
var failures := 0
var scene: Control
func check(ok: bool,message: String) -> void:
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
func touch(point: Vector2,down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = point;e.index=0;e.pressed=down
	Input.parse_input_event(e)
	await process_frame
func drag(from: Vector2,to: Vector2) -> void:
	await touch(from,true)
	var previous := from
	for i in range(1,9):
		var next := from.lerp(to,i/8.0)
		var e := InputEventScreenDrag.new()
		e.position=next;e.relative=next-previous;e.index=0
		Input.parse_input_event(e)
		previous=next
		await process_frame
	await touch(to,false)
func screen(control: Control) -> Vector2:
	return control.get_global_rect().get_center()+Vector2(control.get_window().position)
func scroll_point(scroll: ScrollContainer,local: Vector2) -> Vector2:
	return scroll.get_global_position()+Vector2(scroll.get_window().position)+local
func run() -> void:
	root.size=Vector2i(480,900);root.gui_embed_subwindows=true
	scene=load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start=false;root.add_child(scene)
	scene.set_process(false);scene.paused=true
	scene.colony.advance(Colony.FOUNDING_DURATION)
	await process_frame
	await click(scene.build_catalog_button.get_global_rect().get_center())
	check(scene._build_catalog_dialog.visible and not scene.map_input_allowed(),"Build catalog did not open from its visible button")
	var scroll: TouchScroll=scene._build_catalog_scroll
	var wallet: int=scene.colony.fungus
	await drag(scroll_point(scroll,Vector2(170,340)),scroll_point(scroll,Vector2(170,80)))
	check(scroll.scroll_vertical>180,"Finger drag over room cards did not scroll the choices")
	check(scene.selected_room=="" and scene.colony.fungus==wallet and scene._build_catalog_dialog.visible,"Room card drag activated or paid for a room")
	var before: int=scroll.scroll_vertical
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	await process_frame
	await drag(scroll_point(scroll,Vector2(170,340)),scroll_point(scroll,Vector2(170,80)))
	check(scroll.scroll_vertical>before+150,"Content dragging stopped when its scrollbar was hidden")
	check(scene.selected_room=="" and scene.world_view._touches.is_empty(),"Hidden-bar drag leaked selection or map input")
	# Native bars retain their independent pointer drag behaviour.
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.scroll_vertical=0
	await process_frame
	var bar: VScrollBar=scroll.get_v_scroll_bar()
	var bar_start:=bar.get_global_position()+Vector2(bar.get_window().position)+Vector2(bar.size.x/2,30)
	var bar_end:=bar_start+Vector2(0,180)
	var move:=InputEventMouseMotion.new();move.position=bar_start;move.global_position=bar_start
	root.push_input(move,true)
	var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=bar_start;down.global_position=bar_start
	root.push_input(down,true)
	for i in range(1,7):
		move=InputEventMouseMotion.new();move.position=bar_start.lerp(bar_end,i/6.0);move.global_position=move.position;move.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(move,true)
		await process_frame
	down=down.duplicate();down.pressed=false;down.position=bar_end;down.global_position=bar_end;root.push_input(down,true)
	await process_frame
	check(scroll.scroll_vertical>100 and scene.selected_room=="","Scrollbar drag was captured as a room selection or failed to scroll")
	scroll.scroll_vertical=0
	await process_frame
	bar_start=bar.get_global_position()+Vector2(bar.get_window().position)+Vector2(bar.size.x/2,30)
	await drag(bar_start,bar_start+Vector2(0,150))
	check(scroll.scroll_vertical>100 and scene.selected_room=="","A finger cannot drag the native scrollbar independently")
	var farm: Button=scene.build_catalog_cards.FUNGUS_FARM
	scroll.ensure_control_visible(farm)
	await process_frame;await process_frame
	await click(screen(farm))
	check(scene.selected_room=="FUNGUS_FARM" and not scene._build_catalog_dialog.visible and not scene._build_info_dialog.visible,"Fresh tap after scrolling did not select the intended room directly")
	check(scene.colony.fungus==wallet,"Choosing a room charged for an unconfirmed draft")
	# Closing a modal during a drag must not leave a held pointer in its next opening.
	scene.open_build_catalog();await process_frame
	var held_from:=scroll_point(scroll,Vector2(170,340))
	var held_to:=scroll_point(scroll,Vector2(170,180))
	await touch(held_from,true)
	var held_drag:=InputEventScreenDrag.new();held_drag.index=0;held_drag.position=held_to;held_drag.relative=held_to-held_from
	Input.parse_input_event(held_drag);await process_frame
	scene._build_catalog_dialog.hide()
	scene.open_build_catalog();await process_frame
	await touch(held_to,false)
	check(scene._build_catalog_dialog.visible and scene.selected_room=="FUNGUS_FARM","An old drag release activated the reopened catalog")
	await click(screen(scene.build_catalog_cards.NURSERY_ROOM))
	check(scene.selected_room=="NURSERY_ROOM" and not scene._build_catalog_dialog.visible,"Reopening a mid-drag modal retained a stuck pointer")
	# All six brood cards share the same content gesture, with no selection.
	check(scene.colony.plan_room("REARING_ROOM",0),"Could not prepare specialist UI")
	scene.colony.room_at(0).progress=1
	scene.open_brood();await process_frame
	var old_caste: String=scene.colony.selected_brood_caste
	var brood: TouchScroll=scene._brood_scroll
	await drag(scroll_point(brood,Vector2(170,340)),scroll_point(brood,Vector2(170,70)))
	check(brood.scroll_vertical>180 and scene.colony.selected_brood_caste==old_caste and scene._brood_dialog.visible,"Dragging brood cards selected an ant or failed to scroll")
	brood.ensure_control_visible(scene.caste_buttons.miner);await process_frame;await process_frame
	await click(screen(scene.caste_buttons.miner))
	check(scene.colony.selected_brood_caste=="miner","Fresh tap did not restore card activation after a brood drag")
	scene.open_guide();await process_frame
	await drag(scroll_point(scene._guide_scroll,Vector2(160,400)),scroll_point(scene._guide_scroll,Vector2(160,100)))
	check(scene._guide_scroll.scroll_vertical>200,"Guide text cannot be scrolled with a finger")
	scene._guide_dialog.hide()
	scene.open_quests();await process_frame
	check(not scene._quest_history.visible,"Quest history obscures the current objective by default")
	await click(screen(scene._quest_history_toggle));await process_frame
	await drag(scroll_point(scene._quest_scroll,Vector2(160,450)),scroll_point(scene._quest_scroll,Vector2(160,100)))
	check(scene._quest_scroll.scroll_vertical>200 and scene.colony.fungus==wallet,"Quest history drag changed a reward or did not scroll")
	scene._quest_dialog.hide()
	scene.colony.workers=12;scene.colony.sync_agents()
	scene.open_assignments(0);await process_frame
	await drag(scroll_point(scene._assignment_scroll,Vector2(170,270)),scroll_point(scene._assignment_scroll,Vector2(170,50)))
	check(scene._assignment_scroll.scroll_vertical>150 and not scene.colony.assignment_manual,"Assignment drag changed mode or did not scroll")
	for ant in scene.colony.agents:
		check(int(ant.assigned_room)==-1,"Assignment drag reserved an ant accidentally")
	scene._assignment_dialog.hide()
	# The next-step action opens the exact room selection, without money loss.
	scene.colony.quest_claimed=3
	for i in 3:scene.colony.quest_progress[i]=Colony.QUESTS[i].target
	# A paused colony now offers Resume first. Processing is disabled in this
	# fixture, so use the running state to test the normal build instruction.
	scene.paused=false
	scene.open_quests();await process_frame
	await click(screen(scene._quest_action))
	check(scene.selected_room=="NURSERY_ROOM" and scene._build_info_dialog.visible and not scene._quest_dialog.visible,"Quest action did not open its specific next build step")
	check(scene.colony.fungus==wallet,"Quest action built or charged before confirmation")
	scene.free();await create_timer(0.12).timeout
	if failures==0:print("PASS: content and scrollbar drags, hidden-bar lists, no accidental card activation, fresh-click recovery, six brood cards, guide scrolling, collapsed quest history and direct next-step actions")
	quit(0 if failures==0 else 1)
func _initialize() -> void:call_deferred("run")
