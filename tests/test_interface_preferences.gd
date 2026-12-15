extends SceneTree

var failures := 0
var scene: Control

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func settle() -> void:
	for frame in 4:
		await process_frame

func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = 0
	event.pressed = down
	Input.parse_input_event(event)
	await process_frame

func short_drag(point: Vector2) -> void:
	await touch(point, true)
	for offset in [4, 8, 12]:
		var event := InputEventScreenDrag.new()
		event.index = 0
		event.position = point + Vector2(0, offset)
		event.relative = Vector2(0, 4)
		Input.parse_input_event(event)
		await process_frame
	await touch(point + Vector2(0, 12), false)

func keyboard_accept() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_SPACE
		event.pressed = down
		scene._settings_dialog.push_input(event)
		await process_frame

func check_status_widths() -> void:
	var status: Label = scene.labels.status
	var font: Font = status.get_theme_font("font")
	var font_size: int = status.get_theme_font_size("font_size")
	var available: float = 456 - status.position.x
	var messages: Array[String] = []
	for key in ["SPIDER_FIGHTING", "SPIDER_SHELTERING", "SPIDER_ACTIVE", "SPIDER_SHELTER_WARNING", "SPIDER_WARNING", "COLONY_STRANDED", "FOOD_WARNING", "RAIN_WARNING", "RAIN_ACTIVE", "REMOVE_CONNECTION_CONFIRM", "REMOVE_CONFIRM", "REMOVE_HELP", "INTRO_APPROACH", "INTRO_TUNNEL", "INTRO_CHAMBER", "INTRO_SETTLE", "WAIT_MINER", "WAIT_WORKERS", "WORKERS_APPROACH", "MANUAL_ACTIVE", "BEHAVIOR_SHELTERING", "BEHAVIOR_FOOD_URGENT", "BEHAVIOR_BROOD_CARE", "BEHAVIOR_BALANCED", "BEHAVIOR_RESTING", "CONNECT_TARGET", "CONNECT_HELP", "BUILD_FROM_TARGET", "TAP_SITE", "DRAFT_ADJUST", "DRAFT_UNAVAILABLE", "QUEST_ALL_TITLE"]:
		messages.append(tr(key))
	for kind in Colony.ROOM_TYPES + ["PASSAGE"]:
		messages.append(tr("DIG_STATUS") % [tr(kind), 100, 2])
		messages.append(tr("FILL_STATUS") % [tr(kind), 100, 2])
	for quest in scene.colony.quest_list():
		messages.append(tr("QUEST_HUD") % [tr(quest.title_key), 150, 150])
		messages.append(tr("QUEST_HUD_READY") % tr(quest.title_key))
	for message in messages:
		check(font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= available, "Large HUD status clips: " + message)
	# Exercise the actual per-frame labels as well as their longest formatted
	# variants; runtime refresh must retain the shorter Large-mode build hint.
	scene.colony.chamber_ready = true
	scene.colony.workers = 3
	scene.colony.sync_agents()
	scene.colony.food = 35
	scene.colony.elapsed = 60
	scene.colony.set_assignment_mode(true)
	scene.select_tab("colony")
	scene._process(0)
	check(status.text == tr("MANUAL_ACTIVE"), "Manual assignment status was not exercised")
	scene.select_tab("expedition")
	scene._process(0)
	await settle()
	var expedition: Label = scene.labels.expedition_info
	check(expedition.text.contains(tr("EXPEDITION_HAUL_HINT")), "Missing first haul hint")
	check(expedition.get_line_count() == 2 and expedition.get_rect().end.y <= 813, "Expedition text crosses the footer")
	check(expedition.get_visible_line_count() == 2, "Expedition footer hides text")
	scene.select_tab("build")
	scene._process(0)
	await settle()
	var hint: Label = scene.labels.BUILD_HINT
	check(hint.text == tr("FIRST_CHAMBER_NURSERY"), "Frame refresh hid the first chamber prompt in Large mode")
	var hint_bounds := hint.get_theme_font("font").get_multiline_string_size(hint.text, HORIZONTAL_ALIGNMENT_LEFT, hint.size.x, hint.get_theme_font_size("font_size"))
	check(hint_bounds.y <= hint.size.y, "Large build hint exceeds its fixed reading area")
	check(hint.get_visible_line_count() == hint.get_line_count(), "Large build hint hides a laid-out text line")
	for mode in ["remove", "connect", "target", "build"]:
		scene.remove_mode = mode == "remove"
		scene.connect_mode = mode in ["connect", "target"]
		scene.connection_source = -1 if mode == "target" else -2
		scene._process(0)
		await settle()
		check(hint.get_visible_line_count() == hint.get_line_count(), "Truncated build tip for " + mode)
	for pair in [[scene.speed_button, tr("SPEED") % 16], [scene.quest_button, tr("QUEST_BUTTON_BONUS") % 3], [scene.fungus_button, tr("CURRENCY_BALANCE") % 1234], [scene.build_catalog_button, scene.room_cost_text("PROCESSING_ROOM")]]:
		var button: Button = pair[0]
		var width := button.get_theme_font("font").get_string_size(pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		check(width + button.get_theme_stylebox("normal").get_minimum_size().x <= button.size.x, "Dynamic label overflows: " + pair[1])
	var notice: Label = scene.labels.notice
	for key in ["PLACE_ERROR_FUNGUS", "PLACE_ERROR_PARENT", "SAVED"]:
		scene.show_notice(key)
		await settle()
		check(notice.get_visible_line_count() == notice.get_line_count(), "Notice loses a line: " + key)
		check(notice.get_rect().end.y <= 900, "Notice escapes the display: " + key)
		check(notice.position.y >= 875 if key == "SAVED" else notice.get_rect().end.y < 595, "Wrong feedback area: " + key)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var prefs := InterfacePreferences.new()
	check(not prefs.large_text and not prefs.load_preferences("user://missing-interface.json"), "A missing preference did not retain standard text")
	prefs.large_text = true
	check(prefs.save_preferences("user://interface-test.json"), "Text size preference could not be saved")
	var restored := InterfacePreferences.new()
	check(restored.load_preferences("user://interface-test.json") and restored.large_text, "Large text did not survive a preference round trip")
	for version in [true, false, "1", [], {}, null, 2]:
		Colony.write_snapshot_file("user://interface-invalid.json", JSON.stringify({"version": version, "large_text": false}))
		check(not restored.load_preferences("user://interface-invalid.json") and restored.large_text, "Malformed preference version changed the current selection")
	for value in ["large", 1, [], {}, null]:
		Colony.write_snapshot_file("user://interface-invalid.json", JSON.stringify({"version": 1, "large_text": value}))
		check(not restored.load_preferences("user://interface-invalid.json") and restored.large_text, "Malformed text-size value changed the current selection")
	DirAccess.remove_absolute(InterfacePreferences.PREFS_PATH)
	root.size = Vector2i(480, 900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	await settle()
	var initial_colony: Dictionary = scene.colony.snapshot(false)
	var map_size: Vector2 = scene.world_view.size
	var standard_body: int = scene._quest_body.get_theme_font_size("font_size")
	check(scene.labels.status.get_theme_font_size("font_size") >= 14 and scene.labels.conditions.get_theme_font_size("font_size") >= 14,
		"The ordinary HUD reverted to small status and conditions text")
	check(scene.world_view._lettering.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR and scene.world_view.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"Map lettering and pixel sprites no longer use their intended texture filters")
	scene.open_settings()
	await settle()
	check(scene.text_size_button.text.contains("Standard"), "Settings does not explain the current text size")
	var toggle_point: Vector2 = scene.text_size_button.get_global_rect().get_center() + Vector2(scene._settings_dialog.position)
	await short_drag(toggle_point)
	check(not scene.interface_preferences.large_text, "Dragging the settings list accidentally changed text size")
	scene.text_size_button.grab_focus()
	await keyboard_accept()
	check(scene.interface_preferences.large_text, "A completed list drag blocked the next keyboard activation")
	await keyboard_accept()
	check(not scene.interface_preferences.large_text, "Keyboard activation could not restore standard text")
	await touch(toggle_point, true)
	await touch(toggle_point, false)
	await settle()
	check(scene.interface_preferences.large_text and scene.text_size_button.text.contains("Large"), "Settings toggle did not enable larger text")
	check(scene._quest_body.get_theme_font_size("font_size") >= standard_body * 1.2, "Reading text did not grow by roughly one quarter")
	check(scene.world_view.size == map_size and scene.colony.snapshot(false) == initial_colony, "Text size changed map space or the colony")
	await check_status_widths()
	var settings_content: Control = scene._settings_scroll.get_child(0)
	check(settings_content.size.y <= scene._settings_scroll.size.y or scene._settings_scroll.get_v_scroll_bar().max_value > scene._settings_scroll.get_v_scroll_bar().page, "Settings content is clipped without a usable scrollbar")
	check(scene._settings_scroll.get_global_rect().end.y <= scene._settings_dialog.get_ok_button().get_global_position().y, "Settings content covers its Close action")
	scene._settings_dialog.hide()
	for viewport in [Vector2i(360, 640), Vector2i(393, 852), Vector2i(1280, 800)]:
		root.size = viewport
		scene.open_build_catalog()
		await settle()
		for card in scene.build_catalog_cards.values():
			for child in card.get_children():
				if child is Label:
					check(child.get_rect().end.y <= card.size.y and child.get_rect().end.x <= card.size.x, "Large catalog text escapes its card at " + str(viewport))
		check(scene._build_catalog_scroll.get_global_rect().end.y <= scene._build_catalog_dialog.get_ok_button().get_global_position().y, "Catalog list overlaps Close at " + str(viewport))
		scene._build_catalog_dialog.hide()
		scene.open_brood()
		await settle()
		for card in scene.caste_buttons.values():
			for child in card.get_children():
				if child is Label:
					check(child.get_rect().end.y <= card.size.y, "Large caste text escapes its card at " + str(viewport))
		scene._brood_dialog.hide()
		scene.open_priorities()
		await settle()
		check(scene._priorities_summary.get_global_rect().end.y <= scene._priorities_dialog.get_ok_button().get_global_position().y, "Priorities overlap Close at " + str(viewport))
		scene._priorities_dialog.hide()
		scene.open_guide()
		await settle()
		check(scene._guide_scroll.get_v_scroll_bar().max_value > scene._guide_scroll.size.y, "Large field guide is not scrollable")
		scene._guide_dialog.hide()
	# The preference belongs to the device, not a colony save or import.
	scene.start_new_colony()
	check(scene.interface_preferences.large_text, "Starting a colony reset text size")
	check(restored.load_preferences() and restored.large_text, "Settings did not persist the user's selection")
	scene.set_large_text(false)
	await settle()
	check(scene._quest_body.get_theme_font_size("font_size") == standard_body and scene.world_view.size == map_size, "Returning to Standard compounded font scaling or moved the map")
	check(not restored.load_preferences("user://no-such-interface.json") and restored.large_text, "An absent preference unexpectedly reset an existing selection")
	scene.free()
	await process_frame
	if failures == 0:
		print("PASS: validated device text preference, Settings toggle and persistence, reversible larger reading text, preserved colony/map and scrollable dialog/card layouts across viewports")
	quit(0 if failures == 0 else 1)
