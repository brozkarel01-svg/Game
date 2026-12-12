extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	await process_frame
	assert(scene.labels.TITLE.text == "UNDER THE ROOTS")
	assert(scene.active_tab == "build" and scene.build_catalog_button.visible and not scene.room_picker.visible)
	scene.room_picker.select(1)
	scene.room_picker.item_selected.emit(1)
	assert(scene.selected_room == "NURSERY_ROOM")
	assert(scene._build_info_dialog.visible and scene._build_info_dialog.dialog_text.contains("fungus"))
	scene._build_info_dialog.hide()
	var touch := InputEventMouseButton.new()
	touch.button_index = MOUSE_BUTTON_LEFT
	touch.pressed = true
	touch.position = scene.world_view.world_to_view(Vector2(220, 551)) + Vector2(0, 196)
	scene._gui_input(touch)
	assert(scene.colony.rooms.is_empty() and not scene.placement_preview.is_empty())
	assert(scene.confirm_placement())
	assert(scene.colony.rooms.size() == 1)
	var placed_slot := int(scene.colony.rooms[0].slot)
	scene.select_tab("colony")
	assert(scene.forage_button.visible and not scene.build_catalog_button.visible)
	scene.forage_button.pressed.emit()
	assert(not scene.colony.gather_priority)
	scene.pause_button.pressed.emit()
	assert(scene.paused)
	scene.colony.advance(90)
	for i in 480:
		if scene.colony.room_is_open(placed_slot):
			break
		scene.colony.advance(Colony.STEP)
	assert(scene.colony.room_is_open(placed_slot))
	assert(scene.save_current() == OK)
	var expected: int = scene.colony.workers
	scene.colony.workers = 0
	scene.select_tab("build")
	scene.choose_room(Colony.ROOM_TYPES.find("FUNGUS_FARM") + 1, false)
	scene.restore_colony(false)
	assert(scene.colony.workers == expected and expected >= 3)
	assert(scene.paused)
	assert(scene.selected_room == "" and scene.room_picker.selected == 0, "Loading retained a chamber tool from the old colony")
	scene.select_tab("build")
	scene.remove_button.pressed.emit()
	assert(scene.remove_mode)
	scene._gui_input(touch)
	assert(scene.removal_slot == placed_slot)
	scene._gui_input(touch)
	assert(scene.colony.rooms[0].get("removing", false))
	scene.select_tab("expedition")
	assert(scene.dispatch_button.visible and not scene.remove_button.visible)
	assert(not scene.remove_mode)
	scene.colony.workers = 6
	scene.colony.sync_agents()
	for index in scene.colony.agents.size():
		var agent: Dictionary = scene.colony.agents[index]
		agent.expedition = index < 5
		agent.phase = "idle" if agent.expedition else "return"
		agent.cargo = 0.0 if agent.expedition else 1.0
	scene._process(0)
	scene.reinforce_button.pressed.emit()
	assert(scene.colony.expedition_size == 5 and scene.labels.notice.text == tr("NEED_REINFORCEMENTS"))
	scene.colony.agents[5].phase = "idle"
	scene.colony.agents[5].cargo = 0.0
	scene.reinforce_button.pressed.emit()
	assert(scene.colony.expedition_size == 6 and scene.labels.notice.text == tr("REINFORCED"))
	print("PASS: English UI, build/colony/expedition tabs, planning, priorities, paused save/load, room removal and partial reinforcement")
	scene.free()
	quit()
