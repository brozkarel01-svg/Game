extends Control

@export var restore_on_start := true
var colony := Colony.new()
var active_tab := "build"
var tab_buttons: Dictionary = {}
var tab_controls: Dictionary = {"build": [], "colony": [], "expedition": []}
var pause_button: Button
var speed_button: Button
var dispatch_button: Button
var reinforce_button: Button
var retreat_button: Button
var _suspended := false
var _skip_resume_delta := false
var _web_visibility_callback
var _web_window
var last_away_report: Dictionary = {}
var _report_dialog: AcceptDialog
var _new_dialog: ConfirmationDialog
var worker_frames: Array[Texture2D] = []
var queen_frames: Array[Texture2D] = []
var selected_room := ""
var remove_mode := false
var removal_slot := -1
var removal_connection := Vector2i(-1, -1)
var connect_mode := false
var connection_source := -2
var build_source := -2
var _graphics_interrupted := false
var _web_graphics_callback
var _screen_playing := false
var remove_button: Button
var forage_button: Button
var room_picker: OptionButton
var build_catalog_button: Button
var catalog_inspect_button: Button
var catalog_connect_button: Button
var _build_catalog_dialog: AcceptDialog
var _build_catalog_scroll: TouchScroll
var build_catalog_cards: Dictionary = {}
var world_view: WorldView
var map_scroll := 0.0
var inspector_kind := ""
var inspector_id := -1
var _inspector_dialog: AcceptDialog
var _room_inspector_scroll: TouchScroll
var _surface_policy_panel: VBoxContainer
var _surface_policy_summary: Label
var _surface_policy_title: Label
var _surface_policy_hint: Label
var surface_priority_buttons: Dictionary = {}
var _priorities_dialog: AcceptDialog
var priority_pickers: Dictionary = {}
var priority_counts: Dictionary = {}
var priorities_button: Button
var _priorities_summary: Label
var zoom_in_button: Button
var zoom_out_button: Button
var overview_button: Button
var settings_button: Button
var brood_button: Button
var _settings_dialog: AcceptDialog
var backup_menu: ColonyBackupMenu
var _brood_dialog: AcceptDialog
var music_button: Button
var volume_slider: HSlider
var caste_buttons: Dictionary = {}
var music: ColonyMusic
var _caste_labels: Dictionary = {}
var _brood_help: Label
var _volume_label: Label
var _settings_status: Label
var interface_preferences := InterfacePreferences.new()
var text_size_button: Button
var _settings_scroll: TouchScroll
var assignment_mode_button: Button
var _assignment_dialog: AcceptDialog
var _assignment_roster: VBoxContainer
var assignment_checkboxes: Dictionary = {}
var assign_button: Button
var follow_button: Button
var follow_stop_button: Button
var follow_panel: Panel
var follow_label: Label
var _assignment_room := -1
var _assignment_mode_control: Button
var _assignment_summary: Label
var _assignment_scroll: TouchScroll
var _brood_scroll: TouchScroll
var placement_preview: Dictionary = {}
var confirm_placement_button: Button
var cancel_placement_button: Button
var room_info_button: Button
var _build_info_dialog: AcceptDialog
var _build_info_scroll: TouchScroll
var help_button: Button
var fungus_button: Button
var _guide_dialog: AcceptDialog
var _guide_scroll: TouchScroll
var quest_button: Button
var _quest_dialog: AcceptDialog
var _quest_scroll: TouchScroll
var _quest_heading: Label
var _quest_body: Label
var _quest_reason: Label
var _quest_progress: Label
var _quest_bar: ProgressBar
var _quest_reward: Label
var _quest_claim: Button
var _quest_hint: Label
var _quest_rows: Array[Label] = []
var _quest_action: Button
var _quest_history_toggle: Button
var _quest_history: VBoxContainer
var _quest_bonus_toggle: Button
var _quest_bonus: VBoxContainer
var _quest_bonus_body: Label
var _quest_bonus_claim: Button
var _quest_bonus_action: Button
const SPEEDS := [1, 2, 4, 8, 16]
var previous_agents: Array = []
var previous_agents_by_id: Dictionary = {}
var previous_rooms: Dictionary = {}
var previous_connections: Dictionary = {}
var previous_elapsed := 0.0
var previous_founding := 0.0
var previous_enemy := Vector2.ZERO
var previous_haul: Dictionary = {}
var previous_enemy_present := false
var previous_ready := false
var have_previous := false
var heading_cache: Dictionary = {}
var visual_delta := 0.0
var actor_motion := AntMotion.new()
var speed := 1
var paused := false
var autosave := 0.0
var labels := {}
var notice_time := 0.0
var font := NestUIArt.typeface(850)
var ink := NestUIArt.INK
var muted := Color("38574b")
var light_ink := NestUIArt.CREAM
var world_ink := Color("e9dfbe")
var world_muted := Color("a8ae8b")

func _ready() -> void:
	interface_preferences.load_preferences()
	worker_frames = PixelAnt.frames()
	queen_frames = PixelAnt.frames(true)
	# Frames are 2-unit pixel art and must stay hard-edged. Labels opt back into
	# linear filtering, because text breaks up at fractional display scales.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	TranslationServer.set_locale("en")
	Engine.max_fps = 60
	RenderingServer.set_default_clear_color(NestUIArt.FOREST)
	var backdrop := Panel.new()
	backdrop.position = Vector2(-4, -4)
	backdrop.size = Vector2(488, 908)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_theme_stylebox_override("panel", NestUIArt.panel("forest"))
	add_child(backdrop)
	colony.before_tick.connect(capture_previous)
	world_view = WorldView.new()
	world_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_view.controller = self
	var map_frame := Control.new()
	map_frame.position = Vector2(0, 196)
	map_frame.size = Vector2(480, 399)
	map_frame.clip_contents = true
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_frame)
	world_view.position = Vector2.ZERO
	world_view.size = Vector2(480, 399)
	world_view.clip_contents = true
	map_frame.add_child(world_view)
	build_ui()
	_set_text_and_window_filters(self)
	if restore_on_start:
		colony.encounter_seed = randi() & 0x7fffffff
		restore_colony(true)
	# Music keeps its own preferences and waits for the first touch before
	# resuming an enabled preference, as required by mobile browsers.
	music = ColonyMusic.new()
	add_child(music)
	music.load_preferences()
	refresh_settings()
	interface_preferences.apply(self)
	install_lifecycle_hooks()
	get_tree().auto_accept_quit = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		enter_background()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		leave_background()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not _suspended:
			save_current()
		get_tree().quit()

# Windows are their own viewports and do not inherit the filter above.
func _set_text_and_window_filters(node: Node) -> void:
	if node is Window:
		node.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	elif node is Label:
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for child in node.get_children(true):
		_set_text_and_window_filters(child)

func label_at(key: String, position: Vector2, font_size: int, color: Color = ink, wrap_width: float = 0) -> Label:
	var label := Label.new()
	if wrap_width > 0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size = Vector2(wrap_width, 46)
		label.clip_text = true
	label.text = tr(key)
	label.position = position
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	labels[key] = label
	return label

func button_at(key: String, rect: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size", 18)
	button.pivot_offset = rect.size / 2
	button.button_down.connect(func():
		var tween := create_tween()
		tween.tween_property(button, "scale", Vector2(0.96, 0.96), 0.08))
	button.button_up.connect(func():
		var tween := create_tween()
		tween.tween_property(button, "scale", Vector2.ONE, 0.12))
	button.pressed.connect(action.bind(button))
	add_child(button)
	return button

func panel_at(rect: Rect2, kind: String) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", NestUIArt.panel(kind))
	add_child(panel)
	return panel

func build_interface_theme() -> void:
	theme = Theme.new()
	theme.default_font = NestUIArt.typeface(700)
	for type in ["Button", "OptionButton", "PopupMenu"]:
		theme.set_font("font", type, NestUIArt.pixel_font())
	theme.set_font("font", "CheckBox", theme.default_font)
	theme.set_font("title_font", "Window", NestUIArt.pixel_font())
	theme.set_color("font_color", "Label", ink)
	theme.set_color("font_color", "Button", light_ink)
	theme.set_color("font_hover_color", "Button", light_ink)
	theme.set_color("font_pressed_color", "Button", light_ink)
	theme.set_color("font_hover_pressed_color", "Button", light_ink)
	theme.set_color("font_disabled_color", "Button", Color("536357"))
	theme.set_font_size("font_size", "Label", 16)
	theme.set_font_size("font_size", "Button", 17)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("e9ab44")
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", "Button", focus)
	var window_style := NestUIArt.panel("pine").duplicate()
	# Embedded window titles are drawn above the client rectangle. Expand
	# the opaque frame there too, so the world never shows through the title.
	window_style.expand_margin_left = 8
	window_style.expand_margin_right = 8
	window_style.expand_margin_bottom = 8
	window_style.expand_margin_top = 34
	window_style.content_margin_left = 8
	window_style.content_margin_right = 8
	window_style.content_margin_top = 28
	window_style.content_margin_bottom = 8
	theme.set_stylebox("embedded_border", "Window", window_style)
	theme.set_stylebox("embedded_unfocused_border", "Window", window_style)
	theme.set_color("title_color", "Window", light_ink)
	theme.set_font_size("title_font_size", "Window", NestUIArt.pixel_size(20))
	var dialog_style := NestUIArt.panel("paper").duplicate()
	dialog_style.set_content_margin_all(8)
	theme.set_stylebox("panel", "AcceptDialog", dialog_style)
	var popup_style := NestUIArt.panel("pine").duplicate()
	popup_style.set_content_margin_all(10)
	theme.set_stylebox("panel", "PopupMenu", popup_style)
	theme.set_color("font_color", "PopupMenu", light_ink)
	theme.set_color("font_hover_color", "PopupMenu", Color("fff1cd"))
	theme.set_stylebox("normal", "Button", NestUIArt.panel("leaf"))
	theme.set_stylebox("hover", "Button", NestUIArt.panel("hover"))
	theme.set_stylebox("pressed", "Button", NestUIArt.panel("pine"))
	theme.set_stylebox("hover_pressed", "Button", NestUIArt.panel("pine"))
	theme.set_stylebox("disabled", "Button", NestUIArt.panel("disabled"))
	theme.set_stylebox("hover", "PopupMenu", NestUIArt.panel("leaf"))
	for type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", type, _bar_style(Color("d7c698")))
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(state, type, _bar_style(Color("38574b")))
	theme.set_stylebox("slider", "HSlider", _bar_style(Color("d7c698")))
	for state in ["grabber_area", "grabber_area_highlight"]:
		theme.set_stylebox(state, "HSlider", _bar_style(Color("1b7458")))
	var knob := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	knob.fill(NestUIArt.FOREST)
	knob.fill_rect(Rect2i(2, 2, 12, 12), NestUIArt.HONEY)
	var knob_texture := ImageTexture.create_from_image(knob)
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(state, "HSlider", knob_texture)

func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_content_margin_all(3)
	return style

func build_ui() -> void:
	build_interface_theme()
	# Keep the entire 480×399 playfield available between the two HUD bands.
	panel_at(Rect2(-12, 110, 504, 86), "paper")
	panel_at(Rect2(-12, 595, 504, 218), "paper")
	NestUIArt.sprite(self, NestUIArt.MASCOT, Rect2(13, 6, 55, 46))
	var title := label_at("TITLE", Vector2(76, 15), 21, light_ink)
	title.add_theme_font_override("font", NestUIArt.pixel_font())
	settings_button = button_at("SETTINGS_ICON", Rect2(293, 8, 63, 46), func(_b): open_settings())
	settings_button.tooltip_text = tr("SETTINGS")
	settings_button.add_theme_font_size_override("font_size", 16)
	zoom_out_button = button_at("ZOOM_OUT", Rect2(363, 8, 48, 46), func(_b): world_view.zoom_at(0.8, world_view.size / 2))
	zoom_in_button = button_at("ZOOM_IN", Rect2(418, 8, 48, 46), func(_b): world_view.zoom_at(1.25, world_view.size / 2))
	zoom_out_button.add_theme_font_size_override("font_size", 24)
	zoom_in_button.add_theme_font_size_override("font_size", 24)
	overview_button = button_at("OVERVIEW", Rect2(363, 59, 103, 45), func(_b): world_view.fit_world())
	overview_button.add_theme_font_size_override("font_size", 16)
	label_at("COLONY", Vector2.ZERO, 12, muted).hide()
	quest_button = button_at("QUESTS", Rect2(14, 59, 160, 45), func(_b): open_quests())
	quest_button.add_theme_font_size_override("font_size", 16)
	label_at("resource_stock", Vector2.ZERO, 12, muted).hide()
	fungus_button = button_at("CURRENCY_BALANCE", Rect2(181, 59, 120, 45), func(_b): open_inspector("currency", 0))
	fungus_button.add_theme_font_size_override("font_size", 16)
	help_button = button_at("HELP_ICON", Rect2(308, 59, 48, 45), func(_b): open_guide())
	help_button.tooltip_text = tr("GUIDE_TITLE")
	for action in [settings_button, zoom_out_button, zoom_in_button, overview_button, fungus_button, help_button]:
		NestUIArt.accent(action, "pine")
	var food_icon := AtlasTexture.new()
	food_icon.atlas = NestRenderer.FORAGE_FOOD
	food_icon.region = Rect2(0, 16, 16, 16)
	var portraits := [queen_frames[PixelAnt.WALK_FRAMES], worker_frames[PixelAnt.WALK_FRAMES], food_icon]
	for i in 3:
		var x := 14 + i * 154
		var stat_key: String = ["QUEEN", "ANTS", "FOOD"][i]
		NestUIArt.sprite(self, portraits[i], Rect2(x, 120, 46, 34))
		label_at("stat_title_" + str(i), Vector2(x + 49, 114), 15, muted).text = tr(stat_key)
		var value := label_at("stat_value_" + str(i), Vector2(x + 49, 131), 22)
		value.add_theme_font_override("font", NestUIArt.pixel_font())
		if i > 0:
			var divider := ColorRect.new()
			divider.color = Color("ddceaa")
			divider.position = Vector2(x - 9, 119)
			divider.size = Vector2(2, 36)
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(divider)
	label_at("stats", Vector2.ZERO, 20).hide()
	var conditions := label_at("conditions", Vector2(8, 166), 15, muted)
	conditions.size.x = 464
	conditions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var brood_row := label_at("brood", Vector2(14, 598), 17)
	brood_row.size.x = 452
	brood_row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brood_row.add_theme_font_override("font", NestUIArt.pixel_font())
	var status := label_at("status", Vector2(14, 624), 15, muted)
	status.size.x = 452
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tabs := ["build", "colony", "expedition"]
	for i in tabs.size():
		var tab: String = tabs[i]
		tab_buttons[tab] = button_at("TAB_" + tab.to_upper(), Rect2(14 + i * 154, 651, 144, 46), func(_b): select_tab(tab))
	room_picker = OptionButton.new()
	room_picker.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	room_picker.position = Vector2(24, 705)
	room_picker.size = Vector2(432, 44)
	room_picker.add_theme_font_size_override("font_size", 17)
	var picker_style := NestUIArt.panel("leaf")
	room_picker.add_theme_stylebox_override("normal", picker_style)
	room_picker.add_theme_stylebox_override("hover", picker_style)
	room_picker.add_theme_stylebox_override("pressed", picker_style)
	room_picker.add_theme_color_override("font_color", light_ink)
	room_picker.add_theme_color_override("font_hover_color", light_ink)
	room_picker.add_theme_color_override("font_pressed_color", light_ink)
	room_picker.get_popup().add_theme_font_size_override("font_size", 17)
	room_picker.get_popup().add_theme_constant_override("v_separation", 20)
	room_picker.add_item(tr("INSPECT_TOOL"))
	for kind in Colony.ROOM_TYPES:
		room_picker.add_item(tr("ROOM_WITH_COST") % [tr(kind),colony.room_fungus_cost(kind)])
	room_picker.add_item(tr("CONNECT_ROOMS"))
	room_picker.item_selected.connect(choose_room)
	add_child(room_picker)
	room_picker.hide()
	build_catalog_button = button_at("CHOOSE_CHAMBER",Rect2(14,705,452,48),func(_b): open_build_catalog())
	build_catalog_button.add_theme_font_size_override("font_size",19)
	tab_controls.build.append(build_catalog_button)
	remove_button = button_at("REMOVE", Rect2(14, 761, 144, 44), func(_b):
		clear_placement_preview()
		remove_mode = not remove_mode
		connect_mode = false
		connection_source = -2
		build_source = -2
		removal_connection = Vector2i(-1, -1)
		selected_room = ""
		room_picker.select(0)
		removal_slot = -1
		show_notice("REMOVE_HELP" if remove_mode else "CHOOSE_ROOM"))
	NestUIArt.accent(remove_button, "clay")
	tab_controls.build.append(remove_button)
	var build_hint := label_at("BUILD_HINT", Vector2(170, 761), 15, muted, 286)
	build_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build_hint.size = Vector2(286, 46)
	build_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tab_controls.build.append(build_hint)
	room_info_button = button_at("ROOM_DETAILS",Rect2(166,761,300,44),func(_b): open_build_info())
	room_info_button.add_theme_font_size_override("font_size",14)
	confirm_placement_button = button_at("CONFIRM_PLACEMENT",Rect2(14,761,222,44),func(_b): confirm_placement())
	cancel_placement_button = button_at("CANCEL",Rect2(244,761,222,44),func(_b): cancel_placement())
	NestUIArt.accent(cancel_placement_button, "mint")
	tab_controls.build.append_array([room_info_button,confirm_placement_button,cancel_placement_button])
	priorities_button = button_at("WORK_PRIORITIES", Rect2(14, 705, 298, 48), func(_b): open_priorities())
	tab_controls.colony.append(priorities_button)
	forage_button = button_at("FORAGE", Rect2(322, 705, 144, 48), func(_b):
		colony.set_work_priority("foraging", 0 if colony.work_priority("foraging") > 0 else 1)
		save_current())
	tab_controls.colony.append(forage_button)
	brood_button = button_at("BROOD_CHOICE", Rect2(14, 761, 222, 44), func(_b): open_brood())
	brood_button.add_theme_font_size_override("font_size", 15)
	tab_controls.colony.append(brood_button)
	assignment_mode_button = button_at("WORK_MODE", Rect2(244, 761, 222, 44), func(_b): toggle_assignment_mode())
	assignment_mode_button.add_theme_font_size_override("font_size", 15)
	tab_controls.colony.append(assignment_mode_button)
	dispatch_button = button_at("DISPATCH", Rect2(14, 705, 144, 48), func(_b):
		show_notice("DISPATCHED" if colony.dispatch_expedition() else "NEED_WORKERS"))
	reinforce_button = button_at("REINFORCE", Rect2(168, 705, 144, 48), func(_b):
		show_notice("REINFORCED" if colony.reinforce_expedition() else "NEED_REINFORCEMENTS"))
	retreat_button = button_at("RETREAT", Rect2(322, 705, 144, 48), func(_b):
		colony.retreat_expedition()
		show_notice("RETREATING"))
	tab_controls.expedition.append_array([dispatch_button, reinforce_button, retreat_button])
	var expedition_info := label_at("expedition_info", Vector2(14, 755), 15, muted)
	expedition_info.size = Vector2(452, 55)
	expedition_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expedition_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	expedition_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tab_controls.expedition.append(expedition_info)
	pause_button = button_at("PAUSE", Rect2(14, 823, 110, 48), func(_b):
		paused = not paused
		save_current())
	speed_button = button_at("SPEED", Rect2(134, 823, 112, 48), func(b):
		speed = SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()]
		b.text = tr("SPEED") % speed)
	speed_button.text = tr("SPEED") % speed
	var save_button := button_at("SAVE", Rect2(256, 823, 94, 48), func(_b):
		show_notice("SAVED" if save_current() == OK else "SAVE_FAILED"))
	var load_button := button_at("LOAD", Rect2(360, 823, 106, 48), func(_b): restore_colony(false))
	for action in [pause_button, speed_button, save_button, load_button]:
		NestUIArt.accent(action, "pine")
	var notice := label_at("notice", Vector2(8, 875), 16, light_ink)
	notice.text = ""
	notice.size = Vector2(464, 24)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_dialog = AcceptDialog.new()
	_report_dialog.title = tr("AWAY_TITLE")
	_report_dialog.ok_button_text = tr("CONTINUE")
	_report_dialog.min_size = Vector2i(420, 230)
	add_child(_report_dialog)
	_report_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_dialog.get_label().custom_minimum_size = Vector2(380, 130)
	_new_dialog = ConfirmationDialog.new()
	_new_dialog.title = tr("NEW_COLONY")
	_new_dialog.dialog_text = tr("NEW_CONFIRM")
	_new_dialog.ok_button_text = tr("START_OVER")
	_new_dialog.cancel_button_text = tr("CANCEL")
	_new_dialog.confirmed.connect(start_new_colony)
	add_child(_new_dialog)
	_new_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_new_dialog.get_label().custom_minimum_size = Vector2(380, 100)
	_inspector_dialog = AcceptDialog.new()
	_inspector_dialog.title = tr("INSPECT_TITLE")
	_inspector_dialog.ok_button_text = tr("CLOSE")
	assign_button = _inspector_dialog.add_button(tr("ASSIGN_ANTS"), false, "assign")
	assign_button.hide()
	follow_button = _inspector_dialog.add_button(tr("FOLLOW_ANT"), false, "follow")
	follow_button.hide()
	_inspector_dialog.custom_action.connect(func(action):
		if action == &"assign":
			open_assignments(inspector_id)
		elif action == &"follow":
			follow_inspected_ant())
	add_child(_inspector_dialog)
	_inspector_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_dialog.get_label().custom_minimum_size = Vector2(380, 160)
	_room_inspector_scroll = build_help_scroll(_inspector_dialog)
	_room_inspector_scroll.hide()
	build_surface_policy_controls()
	build_priorities_dialog()
	build_settings_dialog()
	build_brood_dialog()
	build_assignments_dialog()
	build_guide_dialog()
	build_room_info_dialog()
	build_catalog_dialog()
	build_quest_dialog()
	build_follow_controls()
	for i in 3:
		var info := Button.new()
		info.position = Vector2(14 + i * 154, 112)
		info.size = Vector2(144, 50)
		info.flat = true
		for state in ["normal","hover","pressed","focus","disabled"]:
			info.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		info.focus_mode = Control.FOCUS_NONE
		var topic: String = ["queen","population","supplies"][i]
		info.pressed.connect(func(): open_inspector(topic,0))
		add_child(info)
	select_tab("build")

func choose_room(index: int, show_details: bool = true) -> void:
	clear_placement_preview()
	room_picker.select(index)
	connect_mode = index == Colony.ROOM_TYPES.size() + 1
	selected_room = Colony.ROOM_TYPES[index - 1] if index > 0 and not connect_mode else ""
	remove_mode = false
	removal_slot = -1
	removal_connection = Vector2i(-1, -1)
	connection_source = -2
	build_source = -2
	show_notice("CONNECT_HELP" if connect_mode else "INSPECT_HINT" if selected_room == "" else "BUILD_FROM_HELP")
	refresh_placement_controls()
	if selected_room != "" and show_details:
		open_build_info()

func select_tab(tab: String) -> void:
	clear_placement_preview()
	active_tab = tab
	for key in tab_controls:
		for control in tab_controls[key]:
			control.visible = key == tab
	for key in tab_buttons:
		NestUIArt.accent(tab_buttons[key], "honey" if key == tab else "mint")
	if tab != "build":
		connect_mode = false
		connection_source = -2
		build_source = -2
		removal_connection = Vector2i(-1, -1)
		selected_room = ""
		room_picker.select(0)
		remove_mode = false
		removal_slot = -1
	room_picker.hide()
	refresh_placement_controls()

func show_notice(key: String) -> void:
	display_notice(tr(key))

func display_notice(message: String) -> void:
	var notice: Label = labels.notice
	notice.text = message
	# Keep short feedback below the controls. Longer explanations replace
	# the camera hint temporarily so even the last line stays on screen.
	notice.remove_theme_stylebox_override("normal")
	notice.position = Vector2(8, 875)
	if notice.get_line_count() > 1:
		notice.add_theme_stylebox_override("normal", NestUIArt.panel("pine"))
		notice.position.y = 198
	notice.size.y = notice.get_minimum_size().y
	notice_time = 4.0

func _process(delta: float) -> void:
	if _suspended or _graphics_interrupted:
		return
	if _skip_resume_delta:
		delta = 0.0
		_skip_resume_delta = false
	var reading: = (_report_dialog != null and _report_dialog.visible) or (_new_dialog != null and _new_dialog.visible) or (backup_menu != null and backup_menu.is_confirming())
	set_screen_playing(not paused and not reading)
	visual_delta = 0.0 if paused or reading else minf(delta, 0.5) * speed * Colony.BASE_TEMPO
	if not paused and not reading:
		var enemy_before := colony.enemy_present()
		colony.advance(visual_delta)
		if enemy_before and colony.encounter_present() and colony.enemy_health <= 0:
			show_notice(colony.encounter_kind().to_upper() + "_BEATEN")
	if music != null:
		music.set_combat(colony.expedition_status() == "fighting")
	update_actor_motion(visual_delta)
	refresh_follow_controls()
	autosave += delta
	if autosave >= 10:
		autosave = 0
		save_current()
	notice_time -= delta
	if notice_time <= 0 and not labels.notice.text.is_empty():
		labels.notice.text = ""
		labels.notice.remove_theme_stylebox_override("normal")
	labels.COLONY.text = tr("COLONY_PROGRESS") % [colony.workers,colony.population_capacity()]
	labels.stats.text = "%s  1     %s  %d     %s  %.1f" % [tr("QUEEN"), tr("WORKERS"), colony.workers, tr("FOOD"), colony.food]
	labels.stats.add_theme_color_override("font_color", Color("ab3f28") if colony.food_warning() else ink)
	labels.stat_value_0.text = "1"
	labels.stat_value_1.text = tr("POPULATION_SHORT") % [colony.workers,colony.population_capacity()]
	labels.stat_value_2.text = "%.1f" % colony.food
	labels.stat_value_2.add_theme_color_override("font_color", Color("ab3f28") if colony.food_warning() else ink)
	labels.resource_stock.text = tr("RESOURCE_STOCK") % [colony.clay_stock, colony.raw_protein]
	fungus_button.text = tr("CURRENCY_BALANCE") % colony.fungus
	refresh_quest_button()
	var job := colony.active_job()
	if colony.visit_is_harmless():
		labels.status.text = tr("EXPEDITION_HARMLESS")
	elif colony.danger_active():
		labels.status.text = tr("SPIDER_FIGHTING" if colony.expedition_status() == "fighting" else "HUNTER_ACTIVE" if colony.encounter_kind() == "hunter" else "SPIDER_SHELTERING" if colony.behavior_status() == "sheltering" else "SPIDER_ACTIVE")
	elif colony.danger_warning():
		labels.status.text = tr("HUNTER_WARNING" if colony.encounter_kind() == "hunter" else "SPIDER_SHELTER_WARNING" if colony.behavior_status() == "sheltering" else "SPIDER_WARNING")
	elif colony.chamber_ready and colony.workers == 0 and colony.brood.is_empty() and colony.food < 2:
		labels.status.text = tr("COLONY_STRANDED")
	elif colony.food_warning():
		labels.status.text = tr("FOOD_WARNING")
	elif colony.encounter_warning() or colony.enemy_present() or (colony.encounter_kind() == "windfall" and colony.encounter_present()):
		labels.status.text = tr(colony.encounter_kind().to_upper() + ("_WARNING" if colony.encounter_warning() else "_ACTIVE"))
	elif colony.rain_warning():
		labels.status.text = tr("RAIN_WARNING")
	elif colony.rain_active():
		labels.status.text = tr("RAIN_ACTIVE")
	elif remove_mode:
		labels.status.text = tr("REMOVE_CONNECTION_CONFIRM" if removal_connection.y >= 0 else "REMOVE_CONFIRM" if removal_slot >= 0 else "REMOVE_HELP")
	elif not colony.chamber_ready:
		labels.status.text = tr("INTRO_" + colony.founding_phase().to_upper())
	elif not job.is_empty():
		var key := "FILL_STATUS" if job.get("removing", false) else "DIG_STATUS"
		labels.status.text = tr("WAIT_MINER") if colony.work_hits_rock() and colony.excavation_power() <= 0 else tr("WAIT_WORKERS") if colony.workers == 0 else tr("WORKERS_APPROACH") if colony.working_diggers() == 0 else tr(key) % [tr(job.kind), int(job.progress * 100), colony.working_diggers()]
	elif not connect_mode and selected_room == "" and colony.surface_site_visible(Colony.RAIN_SEED_SITE_ID):
		labels.status.text = tr("RAIN_SEED_NOTICE")
	elif active_tab == "colony":
		labels.status.text = tr("MANUAL_ACTIVE") if colony.assignment_manual else tr("BEHAVIOR_" + colony.behavior_status().to_upper())
	elif connect_mode:
		labels.status.text = tr("CONNECT_TARGET" if connection_source >= -1 else "CONNECT_HELP")
	else:
		if not placement_preview.is_empty():
			labels.status.text = tr("DRAFT_ADJUST" if placement_preview.valid else "DRAFT_UNAVAILABLE")
		elif selected_room != "":
			labels.status.text = tr("BUILD_FROM_TARGET" if build_source >= -1 else "TAP_SITE")
		else:
			var quest := colony.quest_status()
			labels.status.text = tr("QUEST_ALL_TITLE") if quest.all_claimed else tr("QUEST_HUD_READY") % tr(quest.title_key) if quest.completed else tr("QUEST_HUD") % [tr(quest.title_key),quest.progress,quest.target]
	labels.status.add_theme_color_override("font_color", Color("ab3f28") if colony.danger_warning() or colony.danger_active() else muted)
	pause_button.text = tr("RESUME" if paused else "PAUSE")
	forage_button.text = tr("FORAGE") + ": " + tr("ON" if colony.gather_priority else "OFF")
	brood_button.text = tr("BROOD_CHOICE") % tr("CASTE_" + colony.selected_brood_caste.to_upper())
	assignment_mode_button.text = tr("WORK_MODE") % tr("MODE_MANUAL" if colony.assignment_manual else "MODE_AUTO")
	var weather := tr("WEATHER_RAIN" if colony.rain_active() else "WEATHER_CLEAR")
	labels.conditions.text = tr("CONDITIONS") % [weather, colony.humidity * 100, colony.development_factor() * 100]
	if colony.lost_workers > 0:
		labels.conditions.text += tr("LOSSES_SHORT") % colony.lost_workers
	var expedition_state := colony.expedition_status()
	var expedition_details := tr("EXPEDITION_CLEAR") % colony.defeated_predators
	var heading := tr("EXPEDITION_" + expedition_state.to_upper()) + " · %d / 6" % colony.expedition_size
	if colony.visit_is_harmless():
		expedition_details = tr("EXPEDITION_HARMLESS")
	elif colony.danger_warning() or colony.danger_active():
		expedition_details = tr("EXPEDITION_INFO") % [colony.expedition_strength(), colony.safe_strength(), colony.enemy_health, colony.enemy_max_health()]
	elif colony.enemy_present():
		expedition_details = tr("EXPEDITION_BEETLE") % [colony.enemy_health, colony.enemy_max_health()]
	elif expedition_state == "none" and colony.completed("PROCESSING_ROOM") == 0:
		heading = tr("EXPEDITION_HAUL_HINT")
	labels.expedition_info.text = heading + "\n" + expedition_details
	dispatch_button.disabled = colony.workers < 3 or colony.expedition_size > 0
	reinforce_button.disabled = colony.workers < 3 or colony.expedition_size <= 0 or colony.expedition_size >= 6
	retreat_button.disabled = colony.expedition_size <= 0
	remove_button.modulate = Color("f3ba93") if remove_mode else Color.WHITE
	labels.brood.text = "%s  %d      %s  %d      %s  %d" % [tr("EGG"), colony.count_stage(0), tr("LARVA"), colony.count_stage(1), tr("PUPA"), colony.count_stage(2)]
	if _inspector_dialog.visible:
		refresh_inspector()
	if _priorities_dialog.visible:
		refresh_priorities()
	if _brood_dialog.visible:
		refresh_brood()
	if _assignment_dialog.visible:
		refresh_assignments()
	if _quest_dialog.visible:
		refresh_quests()
	if not placement_preview.is_empty() and (
		placement_preview.wallet != colony.fungus
		or placement_preview.affordable_food != (colony.food >= Colony.room_food_cost(selected_room))
		or placement_preview.miners != colony.can_excavate_rock()
	):
		update_placement_preview(placement_preview.center)
	refresh_placement_controls()
	world_view.queue_redraw()

func room_center(slot: int) -> Vector2:
	return colony.room_center(slot)

func _gui_input(event: InputEvent) -> void:
	# WorldView consumes real map input; this is also useful for direct tool tests.
	if map_input_allowed() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and Rect2(0, 196, 480, 399).has_point(event.position):
		handle_map_tap(world_view.view_to_world(event.position - Vector2(0, 196)))

func handle_map_tap(point: Vector2) -> void:
	if not map_input_allowed():
		return
	if active_tab == "build" and connect_mode and Rect2(85,345,310,150).has_point(point):
		select_connection_room(-1)
		return
	if active_tab == "build" and remove_mode and Rect2(85, 345, 310, 150).has_point(point):
		show_notice("ROYAL_PROTECTED")
		return
	if active_tab == "build" and not remove_mode and not connect_mode and selected_room in ["", Colony.ROOT_HOLLOW] and colony.root_hollow_hint_visible():
		var offset := point - Colony.ROOT_HOLLOW_CENTER
		var on_crack := offset.length() <= maxf(24, 18.0 / world_view.view_zoom())
		var on_caption := world_view.view_zoom() >= 0.7 and Rect2(-72, 10, 96, 22).has_point(offset)
		if on_crack or on_caption:
			selected_room = Colony.ROOT_HOLLOW
			build_source = -2
			update_placement_preview(Colony.ROOT_HOLLOW_CENTER)
			return
	if active_tab == "build" and selected_room != "" and Rect2(85, 345, 310, 150).has_point(point):
		build_source = -1
		clear_placement_preview()
		show_notice("BUILD_FROM_TARGET")
		return
	if active_tab != "build" or (selected_room == "" and not remove_mode and not connect_mode):
		if inspect_at(point):
			return
	# Only actual chambers have hit targets. Empty soil is free placement,
	# including locations between and beyond the original map's old sites.
	for room in colony.rooms:
		var slot := int(room.slot)
		if not room_hit_rect(slot).has_point(point):
			continue
		if active_tab != "build":
			inspect_room(slot)
			return
		if connect_mode:
			select_connection_room(slot)
		elif remove_mode:
			if room.get("removing", false):
				show_notice("NO_ROOM")
			elif removal_slot != slot:
				removal_connection = Vector2i(-1, -1)
				removal_slot = slot
				show_notice("REMOVE_CONFIRM")
			elif colony.request_removal(slot):
				removal_slot = -1
				show_notice("FILL_QUEUED" if colony.rooms.any(func(r): return int(r.slot) == slot) else "PLAN_CANCELLED")
			else:
				show_notice("CHILD_ROOM_BLOCKS" if colony.has_child_room(slot) else "ROOM_MINERS_BLOCK")
		elif selected_room == "":
			inspect_room(slot)
		elif room_is_complete(slot):
			build_source = slot
			clear_placement_preview()
			show_notice("BUILD_FROM_TARGET")
		else:
			show_notice("SITE_USED")
		return
	if remove_mode:
		for connection in colony.connections:
			if connection.get("removing", false) or distance_to_path(point, colony.connection_path(int(connection.a), int(connection.b))) > 14.0 / world_view.view_zoom():
				continue
			var pair := Vector2i(int(connection.a), int(connection.b))
			if pair != removal_connection:
				removal_slot = -1
				removal_connection = pair
				show_notice("REMOVE_CONNECTION_CONFIRM")
			elif colony.request_connection_removal(pair.x, pair.y):
				removal_connection = Vector2i(-1, -1)
				show_notice("CONNECTION_REMOVED")
			else:
				show_notice("PASSAGE_MINERS_BLOCK")
			return
	elif active_tab == "build" and selected_room != "":
		update_placement_preview(point)
		return
	for rock in EnvironmentArt.rocks():
		var relative: Vector2 = (point - rock.center) / rock.radius
		if relative.length_squared() <= 1:
			show_notice("SOLID_ROCK")
			return

func select_connection_room(slot: int) -> void:
	if slot == -1 and not colony.chamber_ready or slot >= 0 and not room_is_complete(slot):
		show_notice("CONNECT_FINISHED_ONLY")
	elif connection_source == -2:
		connection_source = slot
		show_notice("CONNECT_TARGET")
	elif connection_source == slot:
		connection_source = -2
		show_notice("CONNECT_HELP")
	elif colony.plan_connection(connection_source,slot):
		connection_source = -2
		show_notice("CONNECTION_PLANNED")
		save_current()
	else:
		show_notice("CONNECTION_BLOCKED")

func draft_hit(point: Vector2) -> bool:
	if placement_preview.is_empty():
		return false
	var half := Vector2(maxf(72,24.0/world_view.view_zoom()),maxf(40,24.0/world_view.view_zoom()))
	return Rect2(Vector2(placement_preview.center)-half,half*2).has_point(point)

func update_placement_preview(point: Vector2) -> void:
	if selected_room == "" or active_tab != "build" or not map_input_allowed():
		clear_placement_preview()
		return
	if selected_room == Colony.ROOT_HOLLOW:
		point = Colony.ROOT_HOLLOW_CENTER
	var error := colony.placement_error(selected_room, point, build_source)
	placement_preview = {
		"kind": selected_room, "center": point, "valid": error == "", "error": error,
		"source": colony.placement_source(selected_room, point, build_source),
		"path": colony.placement_path(selected_room, point, build_source),
		"wallet": colony.fungus, "affordable_food": colony.food >= Colony.room_food_cost(selected_room),
		"miners": colony.can_excavate_rock(),
	}
	if error != "":
		show_notice("PLACE_ERROR_" + error.to_upper())
	elif selected_room == "FUNGUS_FARM" and MapLayout.is_damp_soil(point):
		show_notice("DAMP_FARM_BONUS")
	elif selected_room == Colony.ROOT_HOLLOW:
		show_notice("ROOT_HOLLOW_DRAFT")
	else:
		notice_time = 0.0
	refresh_placement_controls()
	world_view.queue_redraw()

func confirm_placement() -> bool:
	if placement_preview.is_empty() or not map_input_allowed() or active_tab != "build":
		return false
	var point: Vector2 = placement_preview.center
	update_placement_preview(point)
	if not placement_preview.valid:
		return false
	var slot := colony.plan_room_at(selected_room,point,build_source)
	if slot < 0:
		show_notice("SITE_ACCESS")
		return false
	world_view.cancel_gesture()
	if selected_room == Colony.ROOT_HOLLOW:
		selected_room = ""
	clear_placement_preview()
	build_source = -2
	show_notice("PLAN_ADDED")
	save_current()
	return true

func cancel_placement() -> void:
	world_view.cancel_gesture()
	if selected_room == Colony.ROOT_HOLLOW:
		selected_room = ""
	clear_placement_preview()
	show_notice("DRAFT_CANCELLED")

func refresh_placement_controls() -> void:
	if confirm_placement_button == null:
		return
	var drafting := active_tab == "build" and not placement_preview.is_empty()
	confirm_placement_button.visible = drafting
	cancel_placement_button.visible = drafting
	confirm_placement_button.disabled = not drafting or not placement_preview.get("valid",false)
	remove_button.visible = active_tab == "build" and not drafting
	room_info_button.visible = active_tab == "build" and not drafting and selected_room != ""
	var choosing := active_tab == "build" and not drafting and selected_room == ""
	var first_chamber := choosing and not remove_mode and not connect_mode and colony.chamber_ready and colony.rooms.is_empty()
	labels.BUILD_HINT.visible = choosing
	build_catalog_button.text = tr("CONNECT_ROOMS") if connect_mode else tr("BUILD_SELECTED") % tr(selected_room) if selected_room != "" else tr("CHOOSE_CHAMBER")
	if first_chamber:
		build_catalog_button.text = tr("CHOOSE_FIRST_CHAMBER")
		labels.BUILD_HINT.text = tr("FIRST_CHAMBER_NURSERY" if colony.fungus >= colony.room_fungus_cost("NURSERY_ROOM") else "FIRST_CHAMBER_FARM")
	elif remove_mode:
		labels.BUILD_HINT.text = tr("REMOVE_HINT")
	elif connect_mode:
		labels.BUILD_HINT.text = tr("CONNECT_END_HINT" if connection_source >= -1 else "CONNECT_START_HINT")
	else:
		labels.BUILD_HINT.text = tr("UI_BUILD_HINT" if interface_preferences.large_text else "BUILD_HINT")
	if drafting and selected_room != Colony.ROOT_HOLLOW:
		var cost := room_cost_text(selected_room)
		build_catalog_button.text = cost if Colony.room_food_cost(selected_room) > 0 else tr("DRAFT_ROOM_COST") % [tr(selected_room), cost]

func clear_placement_preview() -> void:
	placement_preview.clear()
	refresh_placement_controls()
	if world_view != null:
		world_view.queue_redraw()

func build_room_info_dialog() -> void:
	_build_info_dialog = AcceptDialog.new()
	_build_info_dialog.ok_button_text = tr("START_PLACEMENT")
	_build_info_dialog.min_size = Vector2i(420,620)
	add_child(_build_info_dialog)
	# AcceptDialog still measures its built-in text even while it is hidden.
	_build_info_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_info_dialog.get_label().custom_minimum_size.x = 380
	_build_info_dialog.get_label().max_lines_visible = 0
	_build_info_dialog.get_label().hide()
	_build_info_scroll = build_help_scroll(_build_info_dialog)

func build_help_scroll(dialog: AcceptDialog) -> TouchScroll:
	var scroll := TouchScroll.new()
	scroll.position = Vector2(16,12)
	scroll.size = Vector2(388,540)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var body := quest_label(16,366)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	return scroll

func open_build_info() -> void:
	if selected_room == "":
		return
	world_view.cancel_gesture()
	_build_info_dialog.title = tr(selected_room)
	_build_info_dialog.dialog_text = tr("BUILD_ROOM_COST") % room_cost_text(selected_room)+"\n\n"+room_help(selected_room)+"\n\n"+tr("DRAFT_INSTRUCTIONS")
	_build_info_scroll.get_child(0).text = _build_info_dialog.dialog_text
	_build_info_scroll.scroll_vertical = 0
	_build_info_dialog.popup_centered(Vector2i(420,620))

func room_cost_text(kind: String) -> String:
	var fungus_cost := tr("COST_FUNGUS") % colony.room_fungus_cost(kind)
	var food_cost := Colony.room_food_cost(kind)
	if food_cost <= 0:
		return fungus_cost
	return tr("COST_ROOM_FOOD") % [fungus_cost, food_cost, Colony.room_food_upkeep(kind)]

func room_help(kind: String, include_current: bool = true) -> String:
	var explanation := tr(kind+"_HELP")
	if include_current and kind == "LIVING_ROOM":
		var capacity := colony.population_capacity()
		var next_capacity := mini(Colony.MAX_POPULATION,50 if colony.completed("LIVING_ROOM") == 0 else capacity+25)
		explanation += "\n\n"+tr("HOUSING_CURRENT") % [capacity,Colony.MAX_POPULATION]
		explanation += "\n"+(tr("HOUSING_NEXT") % (next_capacity-capacity) if next_capacity > capacity else tr("HOUSING_MAXIMUM"))
	explanation += "\n\n"+tr("ROOM_PLACEMENT_TITLE")+"\n"+tr(kind+"_PLACEMENT")
	return explanation

func room_is_complete(slot: int) -> bool:
	for room in colony.rooms:
		if int(room.slot) == slot and room.progress >= 1 and not room.get("removing", false):
			return true
	return false

func distance_to_path(point: Vector2, path: PackedVector2Array) -> float:
	var distance := INF
	for i in range(1, path.size()):
		distance = minf(distance, point.distance_to(Geometry2D.get_closest_point_to_segment(point, path[i - 1], path[i])))
	return distance

func inspect_at(point: Vector2) -> bool:
	# Keep a busy plant's visible caption and policy marker reachable while its
	# pickup point remains available for selecting the ant harvesting there.
	if world_view.view_zoom() >= 0.7:
		var caption_id := world_view.source_caption_at(point)
		if caption_id >= 0 and colony.surface_site_visible(caption_id):
			open_inspector("surface", caption_id)
			return true
		for site in colony.surface_sites:
			if colony.surface_site_visible(int(site.id)) and NestRenderer.surface_caption_rect(site).has_point(point):
				open_inspector("surface",int(site.id))
				return true
	if colony.carcass_remaining > 0 and point.distance_to(colony.haul_position(visual_haul_progress())) < 26:
		open_inspector("carcass",0)
		return true
	var nearest_brood := -1
	var brood_distance: float = 12.0 / world_view.view_zoom()
	for i in colony.brood.size():
		var distance := world_view.brood_position(i).distance_to(point)
		if distance < brood_distance:
			brood_distance = distance
			nearest_brood = i
	if nearest_brood >= 0:
		open_inspector("brood", int(colony.brood[nearest_brood].id))
		return true
	var nearest_id := -1
	var nearest: float = 18.0 / world_view.view_zoom()
	for id in actor_motion.poses:
		var distance: float = actor_motion.poses[id].position.distance_to(point)
		if distance < nearest:
			nearest = distance
			nearest_id = int(id)
	if nearest_id >= 0:
		open_inspector("worker", nearest_id)
		return true
	if colony.chamber_ready and point.distance_to(Vector2(218, 421)) < maxf(23, 18.0 / world_view.view_zoom()):
		open_inspector("queen", 0)
		return true
	if colony.carcass_remaining > 0 and point.distance_to(colony.carcass_position) < 26:
		open_inspector("carcass", 0)
		return true
	for site in colony.surface_sites:
		if colony.surface_site_visible(int(site.id)) and point.distance_to(colony.surface_site_position(int(site.id))) < maxf(25,18.0/world_view.view_zoom()):
			open_inspector("surface",int(site.id))
			return true
	for patch in colony.resource_patches:
		if colony.rooms.any(func(room): return room_hit_rect(int(room.slot)).has_point(point)):
			break
		if patch.get("discovered", false) and point.distance_to(Vector2(patch.x, patch.y)) < maxf(24, 18.0 / world_view.view_zoom()):
			open_inspector("resource", int(patch.id))
			return true
	return false

func inspect_room(slot: int) -> bool:
	for room in colony.rooms:
		if int(room.slot) == slot:
			open_inspector("room", slot)
			return true
	return false

func open_inspector(kind: String, id: int) -> void:
	world_view.cancel_gesture()
	inspector_kind = kind
	inspector_id = id
	_room_inspector_scroll.scroll_vertical = 0
	refresh_inspector()
	_inspector_dialog.popup_centered(Vector2i(420,620) if kind == "room" else Vector2i(420,400) if kind == "surface" else Vector2i(420,250))

func build_surface_policy_controls() -> void:
	_surface_policy_panel = VBoxContainer.new()
	_surface_policy_panel.position = Vector2(16,12)
	_surface_policy_panel.size = Vector2(388,314)
	_surface_policy_panel.add_theme_constant_override("separation",12)
	_surface_policy_panel.hide()
	_inspector_dialog.add_child(_surface_policy_panel)
	_surface_policy_summary = Label.new()
	_surface_policy_summary.custom_minimum_size = Vector2(380,50)
	_surface_policy_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_surface_policy_summary.add_theme_font_size_override("font_size",16)
	_surface_policy_panel.add_child(_surface_policy_summary)
	_surface_policy_title = Label.new()
	_surface_policy_title.add_theme_font_size_override("font_size",15)
	_surface_policy_panel.add_child(_surface_policy_title)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation",8)
	_surface_policy_panel.add_child(choices)
	for level in 3:
		var button := Button.new()
		button.text = tr("SURFACE_POLICY_"+str(level))
		button.custom_minimum_size = Vector2(120,48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size",15)
		button.pressed.connect(func(): choose_surface_priority(level))
		choices.add_child(button)
		surface_priority_buttons[level] = button
	_surface_policy_hint = Label.new()
	_surface_policy_hint.custom_minimum_size = Vector2(380,58)
	_surface_policy_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_surface_policy_hint.add_theme_font_size_override("font_size",14)
	_surface_policy_panel.add_child(_surface_policy_hint)
	var safety := Label.new()
	safety.text = tr("SURFACE_POLICY_SAFETY")
	safety.custom_minimum_size = Vector2(380,56)
	safety.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	safety.add_theme_font_size_override("font_size",13)
	safety.add_theme_color_override("font_color",muted)
	_surface_policy_panel.add_child(safety)

func choose_surface_priority(level: int) -> void:
	if inspector_kind != "surface" or not _inspector_dialog.visible:
		return
	if colony.set_surface_priority(inspector_id,level):
		save_current()
	refresh_inspector()

func refresh_surface_policy(site: Dictionary) -> void:
	var visible_ := inspector_kind == "surface" and not site.is_empty() and colony.surface_site_visible(inspector_id)
	_surface_policy_panel.visible = visible_
	_room_inspector_scroll.visible = inspector_kind == "room"
	_inspector_dialog.get_label().visible = not visible_ and inspector_kind != "room"
	_inspector_dialog.get_label().max_lines_visible = 0 if inspector_kind == "room" else -1
	if not visible_:
		return
	var level := colony.surface_priority(inspector_id)
	_surface_policy_summary.text = tr("SURFACE_DETAILS") % [float(site.remaining),float(site.capacity)]
	if inspector_id == Colony.RAIN_SEED_SITE_ID:
		_surface_policy_summary.text += "\n" + tr("RAIN_SEED_EXPIRES") % eta_text(colony.rain_seed_time_remaining())
	else:
		_surface_policy_summary.text += "\n" + (tr("SURFACE_WAIT") % eta_text(colony.surface_site_regrow_eta(inspector_id)) if site.remaining <= 0 else tr("SURFACE_POLICY_READY"))
	_surface_policy_title.text = tr("SURFACE_POLICY_CURRENT") % tr("SURFACE_POLICY_"+str(level))
	_surface_policy_hint.text = tr("SURFACE_POLICY_HELP_"+str(level))
	for value in surface_priority_buttons:
		var button: Button = surface_priority_buttons[value]
		button.set_pressed_no_signal(int(value)==level)
		button.modulate = Color("d7e9a9") if int(value)==level else Color.WHITE

func eta_text(seconds: float) -> String:
	var real_seconds := int(ceil(seconds / (Colony.BASE_TEMPO * speed)))
	var estimate := tr("ETA_SECONDS") % real_seconds if real_seconds < 60 else tr("ETA_MINUTES") % [real_seconds / 60, real_seconds % 60]
	return tr("ETA_FROZEN") % estimate if paused else estimate

func task_text(agent: Dictionary) -> String:
	var caring: bool = agent.get("cargo_kind", "plant") == "care" and agent.phase in ["outbound", "collect", "return"]
	return tr("TASK_PLANT_CARE" if caring else "TASK_" + str(agent.phase).to_upper())

func refresh_inspector() -> void:
	var title := ""
	var body := ""
	match inspector_kind:
		"brood":
			for item in colony.brood:
				if int(item.id) != inspector_id:
					continue
				var stage := int(item.stage)
				title = tr(Colony.STAGES[stage].to_upper()) + " #%d" % inspector_id
				body = tr("BROOD_NEXT_" + str(stage)) % eta_text(colony.brood_eta(item))
				body = tr("BROOD_CASTE") % tr("CASTE_" + str(item.get("caste", "worker")).to_upper()) + "\n" + body
				body += "\n" + tr("BROOD_ADULT") % eta_text(colony.brood_eta(item, true))
				body += "\n" + tr("BROOD_CARE") % [colony.active_nurses(), colony.brood_care_bonus() * 100]
				body += "\n\n" + tr("BROOD_CONDITIONS") % [colony.development_factor() * 100, colony.humidity * 100]
		"worker":
			for agent in colony.agents:
				if int(agent.id) != inspector_id:
					continue
				var caste_name := tr("CASTE_" + str(agent.get("caste", "worker")).to_upper())
				title = tr("ANT_NUMBER") % [caste_name, inspector_id]
				body = tr("ANT_CASTE") % caste_name
				body += "\n" + tr("WORKER_TASK") % task_text(agent)
				var role: String = colony.work_role(agent)
				if role in Colony.WORK_ROLES:
					body += "\n" + tr("WORKER_PRIORITY") % tr("PRIORITY_" + str(colony.work_priority(role)))
				body += "\n" + tr("ASSIGNMENT_" + colony.assignment_reason(agent).to_upper())
				var cargo_key := "CARGO_" + str(agent.get("cargo_kind", "plant")).to_upper()
				if agent.phase in ["mining_outbound", "mining_collect", "mining_return"] and agent.get("cargo_kind", "") == "protein":
					cargo_key = "CARGO_NUTRIENTS"
				elif agent.cargo > 0 and agent.get("cargo_kind", "plant") == "plant" and int(agent.get("forage_site", -1)) >= 0:
					cargo_key = "SURFACE_" + colony.carried_plant_kind(agent).to_upper()
				body += "\n" + tr("WORKER_CARGO") % [agent.cargo, tr(cargo_key)]
				var assigned_kind := colony.assignment_room_kind(agent)
				body += "\n" + tr("ANT_RESERVED") % tr(assigned_kind) if assigned_kind != "" else "\n" + tr("ANT_UNRESERVED")
				if agent.get("expedition", false):
					body += "\n\n" + tr("WORKER_PATROL")
		"queen":
			title = tr("QUEEN")
			body = tr("QUEEN_DETAILS") % [colony.workers, colony.brood.size(), eta_text(maxf(0, Colony.LAY_INTERVAL - colony.lay_clock) / colony.laying_speed())]
			body += "\n" + tr("QUEEN_BROOD_CHOICE") % [tr("CASTE_" + colony.selected_brood_caste.to_upper()), colony.brood_caste_cost(colony.selected_brood_caste)]
			if colony.food < colony.brood_caste_cost(colony.selected_brood_caste) or colony.workers + colony.brood.size() >= colony.population_capacity():
				body += "\n\n" + tr("QUEEN_WAIT")
		"carcass":
			title = tr("SPIDER_REMAINS")
			body = tr("CARCASS_DETAILS") % colony.carcass_remaining+"\n\n"+haul_status_text()
		"currency":
			title = tr("FUNGUS_CURRENCY")
			body = tr("CURRENCY_DETAILS") % colony.fungus
		"supplies":
			title = tr("SUPPLIES_TITLE")
			body = tr("SUPPLIES_DETAILS") % [maxf(0,colony.food-colony.protein_food),colony.protein_food,colony.raw_protein,colony.clay_stock,colony.fungus]
		"population":
			title = tr("ANTS")
			body = tr("POPULATION_DETAILS") % [colony.workers,colony.population_capacity()]
		"surface":
			var site := colony.surface_site_at(inspector_id)
			if inspector_id == Colony.RAIN_SEED_SITE_ID:
				title = tr("RAIN_SEED_SITE")
				if not colony.surface_site_visible(inspector_id):
					body = tr("RAIN_SEED_GONE")
			elif not site.is_empty():
				title = tr("SURFACE_"+str(site.kind).to_upper())
				body = tr("SURFACE_DETAILS") % [float(site.remaining),float(site.capacity)]
				body += "\n" + (tr("SURFACE_WAIT") % eta_text(colony.surface_site_regrow_eta(inspector_id)) if site.remaining <= 0 else tr("SURFACE_HARVEST_HELP"))
		"resource":
			for patch in colony.resource_patches:
				if int(patch.id) != inspector_id:
					continue
				title = tr("RESOURCE_" + str(patch.kind).to_upper())
				body = tr("RESOURCE_DETAILS") % float(patch.remaining)
				body += "\n\n" + tr("RESOURCE_" + str(patch.kind).to_upper() + "_HELP")
		"room":
			for room in colony.rooms:
				if int(room.slot) != inspector_id:
					continue
				title = tr(room.kind)
				body = room_help(room.kind) + "\n\n" + tr("ROOM_PROGRESS") % (room.progress * 100)
				body += "\n" + tr("ROOM_PRESENT") % room_workers_present(int(room.slot))
				if room.kind == "PANTRY_ROOM":
					body += "\n" + tr("ROOM_FOOD") % [colony.food, colony.food_capacity()]
				if room.kind == "LIVING_ROOM":
					body += "\n" + tr("ROOM_POPULATION") % [colony.workers, colony.population_capacity()]
				if Colony.is_brood_room(room.kind):
					body += "\n" + tr("ROOM_BROOD") % [room_brood_count(int(room.slot), 0), room_brood_count(int(room.slot), 1), room_brood_count(int(room.slot), 2)]
					body += "\n" + tr("BROOD_CARE") % [colony.active_nurses(), colony.brood_care_bonus() * 100]
				if room.kind == "NURSERY_ROOM":
					body += "\n" + tr("LAYING_SPEED") % [(colony.laying_speed() - 1.0) * 100, colony.staffed_nurseries()]
				if room.kind == "VENTILATION_ROOM":
					body += "\n" + tr("ROOM_CLIMATE") % [colony.humidity * 100, colony.development_factor() * 100]
				if room.kind == "PROCESSING_ROOM":
					body += "\n" + tr("PROTEIN_STOCK") % [colony.raw_protein, colony.protein_food]
				if room.kind == "REFUSE_ROOM":
					body += "\n" + tr("WASTE_STOCK") % colony.waste
				if room.kind == "REARING_ROOM":
					body += "\n" + tr("SPECIALISTS_READY" if colony.can_raise_caste("nurse") else "SPECIALISTS_LOCKED")
				if room.kind == "GUARD_ROOM":
					body += "\n" + tr("GUARD_POST_DETAILS")
				if room.kind == "FUNGUS_FARM":
					body += "\n" + tr("FARM_DETAILS") % colony.fungus
					if MapLayout.is_damp_soil(colony.room_center(inspector_id)):
						body += "\n" + tr("DAMP_FARM_BONUS")
				if room.kind == "MINE_ROOM":
					body += "\n" + tr("MINE_STOCK") % [colony.clay_stock, colony.raw_protein, colony.lining_spent]
				if room.kind == Colony.ROOT_HOLLOW and room.progress >= 1.0:
					body += "\n" + tr("ROOT_HOLLOW_STOCK") % float(colony.resource_at(Colony.ROOT_SEED_CACHE_ID).get("remaining", 0.0))
	if title == "":
		title = tr("INSPECT_TITLE")
		body = tr("INSPECT_GONE")
	_inspector_dialog.title = title
	_inspector_dialog.dialog_text = body
	if inspector_kind == "room":
		_room_inspector_scroll.get_child(0).text = body
	assign_button.visible = inspector_kind == "room" and title != tr("INSPECT_TITLE")
	assign_button.disabled = not room_is_complete(inspector_id)
	follow_button.visible = inspector_kind == "worker" and title != tr("INSPECT_TITLE")
	follow_button.text = tr("FOLLOW_STOP" if world_view.followed_ant_id == inspector_id else "FOLLOW_ANT")
	refresh_surface_policy(colony.surface_site_at(inspector_id) if inspector_kind == "surface" else {})

# Simulation remains deterministic at 4 Hz. Visual state interpolates the last
# two ticks on every rendered frame; loads and actor count changes snap safely.
func capture_previous() -> void:
	var haul = colony.get("carcass_haul")
	previous_haul = haul.duplicate(true) if haul is Dictionary else {}
	previous_agents = colony.agents.duplicate(true)
	previous_agents_by_id.clear()
	for agent in previous_agents:
		previous_agents_by_id[int(agent.id)] = agent
	previous_rooms.clear()
	previous_connections.clear()
	for connection in colony.connections:
		previous_connections[Vector2i(int(connection.a), int(connection.b))] = connection.duplicate(true)
	for room in colony.rooms:
		previous_rooms[int(room.slot)] = room.duplicate(true)
	previous_elapsed = colony.elapsed
	previous_founding = colony.founding_elapsed
	previous_ready = colony.chamber_ready
	previous_enemy = colony.enemy_position()
	previous_enemy_present = colony.enemy_present()
	have_previous = true

func reset_visuals() -> void:
	have_previous = false
	previous_haul.clear()
	previous_agents.clear()
	previous_agents_by_id.clear()
	previous_rooms.clear()
	previous_connections.clear()
	heading_cache.clear()
	actor_motion.clear()

func visual_alpha() -> float:
	return clampf(colony.accumulator / Colony.STEP, 0, 1)

func visual_time() -> float:
	return lerpf(previous_elapsed, colony.elapsed, visual_alpha()) if have_previous else colony.elapsed

func visual_founding_time() -> float:
	return lerpf(previous_founding, colony.founding_elapsed, visual_alpha()) if have_previous else colony.founding_elapsed

func visual_agent(index: int) -> Dictionary:
	var current: Dictionary = colony.agents[index]
	if not have_previous:
		return current
	var previous: Dictionary = previous_agents_by_id.get(int(current.id), {})
	if previous.is_empty() or previous.slot != current.slot:
		return current
	var view := current.duplicate()
	if previous.phase == "spoil" and current.phase == "spoil":
		view.travel = lerpf(previous.travel, current.travel, visual_alpha())
	# Only travelling states share the meaning of the distance fraction. Idle,
	# digging and a new trip must never interpolate a reset or a different job.
	if previous.phase in ["outbound", "collect", "carcass_outbound", "carcass_collect", "return", "deliver"] and current.phase in ["outbound", "collect", "carcass_outbound", "carcass_collect", "return", "deliver"] and previous.get("cargo_kind", "plant") == current.get("cargo_kind", "plant"):
		view.travel = lerpf(previous.travel, current.travel, visual_alpha())
	if (previous.phase == "outbound" and current.phase == "collect") or (previous.phase == "carcass_outbound" and current.phase == "carcass_collect"):
		view.phase = previous.phase
	elif previous.phase == "return" and current.phase == "deliver":
		view.phase = "return"
	return view

func update_actor_motion(delta: float) -> void:
	var views: Array = []
	for index in colony.agents.size():
		views.append(visual_agent(index))
	actor_motion.update(colony, views, visual_time(), delta, visual_work_job())
	world_view.update_follow_camera()

func visual_room_progress(room: Dictionary) -> float:
	var slot := int(room.slot)
	if have_previous and previous_rooms.has(slot):
		var old: Dictionary = previous_rooms[slot]
		if old.kind == room.kind and old.get("removing", false) == room.get("removing", false):
			return lerpf(old.progress, room.progress, visual_alpha())
	return room.progress

func visual_connection_progress(connection: Dictionary) -> float:
	var pair := Vector2i(int(connection.a), int(connection.b))
	if have_previous and previous_connections.has(pair):
		var old: Dictionary = previous_connections[pair]
		if old.get("removing", false) == connection.get("removing", false):
			return lerpf(old.progress, connection.progress, visual_alpha())
	return connection.progress

func visual_work_job() -> Dictionary:
	var job := colony.active_job()
	job["haul_progress"] = visual_haul_progress()
	if not job.has("type"):
		return job
	job["key"] = colony.work_key()
	if job.type == "room":
		job.progress = visual_room_progress(colony.room_at(int(job.slot)))
	else:
		for connection in colony.connections:
			if int(connection.a) == int(job.a) and int(connection.b) == int(job.b):
				job.progress = visual_connection_progress(connection)
				break
	job["front"] = colony.work_front_at(float(job.progress))
	return job

func visual_work_front() -> Vector2:
	var job := visual_work_job()
	return job.get("front",MapLayout.HUB)

func smooth_heading(_index: int, angle: float) -> float:
	return angle

func save_current() -> Error:
	OfflineProgress.stamp(colony, Time.get_unix_time_from_system(), paused)
	SaveCheckpoint.save(colony)
	return colony.save_game()

func install_backup(candidate: Colony) -> Error:


	OfflineProgress.stamp(candidate, Time.get_unix_time_from_system(), candidate.saved_paused)
	var result: = candidate.save_game()
	if result != OK:
		return result
	colony = candidate
	colony.before_tick.connect(capture_previous)
	SaveCheckpoint.save(colony)
	paused = colony.saved_paused
	_skip_resume_delta = true
	autosave = 0.0
	last_away_report.clear()
	world_view.cancel_gesture()
	world_view.reset_camera()
	map_scroll = 0.0
	for dialog in [_settings_dialog, _inspector_dialog, _assignment_dialog, _guide_dialog, _quest_dialog, _build_catalog_dialog, _build_info_dialog, _priorities_dialog, _brood_dialog, _report_dialog, _new_dialog]:
		dialog.hide()
	clear_placement_preview()
	selected_room = ""
	room_picker.select(0)
	remove_mode = false
	connect_mode = false
	build_source = -2
	connection_source = -2
	removal_connection = Vector2i(-1, -1)
	removal_slot = -1
	reset_visuals()
	select_tab("build")
	show_notice("BACKUP_IMPORTED")
	return OK

func restore_colony(quiet: bool = false) -> void:
	world_view.cancel_gesture()
	_build_info_dialog.hide()
	_build_catalog_dialog.hide()
	var loaded := colony.load_game()
	loaded = SaveCheckpoint.restore_newer(colony) or loaded
	if not loaded:
		if not quiet:
			show_notice("NO_SAVE")
		return
	world_view.stop_following()
	_skip_resume_delta = true
	paused = colony.saved_paused
	last_away_report = OfflineProgress.apply(colony, Time.get_unix_time_from_system())
	# Consume the absence before another Load or visibility callback can claim it.
	save_current()
	reset_visuals()
	_inspector_dialog.hide()
	_assignment_dialog.hide()
	_guide_dialog.hide()
	_quest_dialog.hide()
	_build_catalog_dialog.hide()
	_build_info_dialog.hide()
	selected_room = ""
	room_picker.select(0)
	remove_mode = false
	connect_mode = false
	build_source = -2
	connection_source = -2
	removal_connection = Vector2i(-1, -1)
	removal_slot = -1
	clear_placement_preview()
	if float(last_away_report.get("seconds", 0)) >= 1:
		show_away_report()
	elif not quiet:
		show_notice("LOADED")

func show_away_report() -> void:
	if last_away_report.is_empty():
		_report_dialog.dialog_text = tr("AWAY_NONE")
	elif last_away_report.get("paused", false):
		_report_dialog.dialog_text = tr("AWAY_PAUSED")
	else:
		var seconds := int(last_away_report.get("seconds", 0))
		_report_dialog.dialog_text = tr("AWAY_SUMMARY") % [seconds, last_away_report.get("food_delta", 0.0), int(last_away_report.get("workers_delta", 0))]
		if last_away_report.get("capped", false):
			_report_dialog.dialog_text += "\n\n" + tr("AWAY_CAPPED")
	_report_dialog.popup_centered(Vector2i(420, 230))

func start_new_colony() -> void:
	colony = Colony.new()
	colony.encounter_seed = randi() & 0x7fffffff
	colony.before_tick.connect(capture_previous)
	paused = false
	connect_mode = false
	build_source = -2
	connection_source = -2
	removal_connection = Vector2i(-1, -1)
	remove_mode = false
	removal_slot = -1
	_suspended = false
	last_away_report.clear()
	map_scroll = 0.0
	world_view.reset_camera()
	_priorities_dialog.hide()
	_settings_dialog.hide()
	_brood_dialog.hide()
	_assignment_dialog.hide()
	_guide_dialog.hide()
	_quest_dialog.hide()
	_build_catalog_dialog.hide()
	_build_info_dialog.hide()
	clear_placement_preview()
	selected_room = ""
	room_picker.select(0)
	_inspector_dialog.hide()
	reset_visuals()
	select_tab("build")
	save_current()

func enter_background() -> void:
	if _suspended or not is_node_ready():
		return
	world_view.cancel_gesture()
	set_screen_playing(false)
	if music != null:
		music.set_suspended(true)
	save_current()
	_suspended = true

func leave_background() -> void:
	if not _suspended:
		return
	_suspended = false
	if music != null:
		music.set_suspended(_graphics_interrupted)
	_skip_resume_delta = true
	last_away_report = OfflineProgress.apply(colony, Time.get_unix_time_from_system())
	save_current()
	reset_visuals()


	if float(last_away_report.get("seconds", 0)) >= 1 and map_input_allowed():
		show_away_report()

func install_lifecycle_hooks() -> void:
	if not OS.has_feature("web"):
		return
	_web_visibility_callback = JavaScriptBridge.create_callback(func(args):
		if args.size() > 0 and bool(args[0]):
			enter_background()
		else:
			leave_background())
	_web_window = JavaScriptBridge.get_interface("window")
	_web_window.utrVisibility = _web_visibility_callback
	_web_graphics_callback = JavaScriptBridge.create_callback(func(_args): graphics_interrupted())
	_web_window.utrGraphicsLost = _web_graphics_callback
	JavaScriptBridge.eval("window.utrHiddenHandler = () => window.utrVisibility(document.hidden); window.utrPageHandler = () => window.utrVisibility(true); window.utrPageShowHandler = () => window.utrVisibility(document.hidden); document.addEventListener('visibilitychange', window.utrHiddenHandler); window.addEventListener('pagehide', window.utrPageHandler); window.addEventListener('pageshow', window.utrPageShowHandler);")

func _exit_tree() -> void:
	if OS.has_feature("web") and _web_window != null:
		JavaScriptBridge.eval("document.removeEventListener('visibilitychange', window.utrHiddenHandler); window.removeEventListener('pagehide', window.utrPageHandler); window.removeEventListener('pageshow', window.utrPageShowHandler); window.utrVisibility = null; window.utrGraphicsLost = null; if (window.utrSetPlaying) window.utrSetPlaying(false);")


func graphics_interrupted() -> void:
	if _graphics_interrupted:
		return
	_graphics_interrupted = true
	world_view.cancel_gesture()
	set_screen_playing(false)
	if music != null:
		music.set_suspended(true)
	# Persist the player's original pause choice, then freeze this broken frame.
	# The HTML recovery button reloads and restores this checkpoint normally.
	save_current()

func set_screen_playing(playing: bool) -> void:
	if playing == _screen_playing:
		return
	_screen_playing = playing
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.utrSetPlaying) window.utrSetPlaying(" + ("true" if playing else "false") + ");")

func map_input_allowed() -> bool:
	if _graphics_interrupted or _suspended:
		return false
	if backup_menu != null and backup_menu.is_open():
		return false
	for dialog in [_report_dialog, _new_dialog, _inspector_dialog, _priorities_dialog, _settings_dialog, _brood_dialog, _assignment_dialog, _guide_dialog, _build_info_dialog, _build_catalog_dialog, _quest_dialog]:
		if dialog != null and dialog.visible:
			return false
	return room_picker == null or not room_picker.get_popup().visible

func map_pointer_blocked(viewport_point: Vector2) -> bool:
	# Native touch is handled before GUI dispatch, so the floating HUD must
	# reserve its area explicitly as well as blocking ordinary mouse input.
	if follow_panel == null or not follow_panel.is_visible_in_tree():
		return false
	var local := follow_panel.get_global_transform_with_canvas().affine_inverse() * viewport_point
	return Rect2(Vector2.ZERO, follow_panel.size).has_point(local)

func room_hit_rect(slot: int) -> Rect2:
	var half := Vector2(maxf(66, 22.0 / world_view.view_zoom()), maxf(32, 22.0 / world_view.view_zoom()))
	return Rect2(room_center(slot) - half, half * 2)

func room_workers_present(slot: int) -> int:
	var count := 0
	var bounds := Rect2(room_center(slot) - Vector2(66, 32), Vector2(132, 64))
	for pose in actor_motion.poses.values():
		if bounds.has_point(pose.position):
			count += 1
	return count

func room_brood_count(slot: int, stage: int) -> int:
	var count := 0
	var bounds := Rect2(room_center(slot) - Vector2(66, 32), Vector2(132, 64))
	for i in colony.brood.size():
		if int(colony.brood[i].stage) == stage and bounds.has_point(world_view.brood_position(i)):
			count += 1
	return count

func build_priorities_dialog() -> void:
	_priorities_dialog = AcceptDialog.new()
	_priorities_dialog.title = tr("WORK_PRIORITIES")
	_priorities_dialog.ok_button_text = tr("CLOSE")
	_priorities_dialog.min_size = Vector2i(420, 450)
	add_child(_priorities_dialog)
	_priorities_dialog.get_label().hide()
	var content := VBoxContainer.new()
	content.position = Vector2(16, 12)
	content.size = Vector2(388, 370)
	content.add_theme_constant_override("separation", 10)
	_priorities_dialog.add_child(content)
	var explanation := Label.new()
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.custom_minimum_size = Vector2(364, 48)
	explanation.text = tr("PRIORITY_HELP")
	explanation.add_theme_font_size_override("font_size", 14)
	content.add_child(explanation)
	for role in Colony.WORK_ROLES:
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 48
		row.add_theme_constant_override("separation", 10)
		content.add_child(row)
		var name_label := Label.new()
		name_label.text = tr("ROLE_" + str(role).to_upper())
		name_label.custom_minimum_size.x = 110
		name_label.add_theme_font_size_override("font_size", 16)
		row.add_child(name_label)
		var picker := OptionButton.new()
		picker.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		picker.custom_minimum_size = Vector2(128, 44)
		picker.add_theme_font_size_override("font_size", 16)
		picker.get_popup().add_theme_font_size_override("font_size", 16)
		picker.get_popup().add_theme_constant_override("v_separation", 20)
		for level in 3:
			picker.add_item(tr("PRIORITY_" + str(level)))
		picker.item_selected.connect(func(level):
			colony.set_work_priority(role, level)
			refresh_priorities()
			save_current())
		row.add_child(picker)
		priority_pickers[role] = picker
		var count_label := Label.new()
		count_label.add_theme_font_size_override("font_size", 13)
		row.add_child(count_label)
		priority_counts[role] = count_label
	_priorities_summary = Label.new()
	_priorities_summary.add_theme_font_size_override("font_size", 13)
	_priorities_summary.custom_minimum_size = Vector2(364, 42)
	_priorities_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_priorities_summary)

func open_priorities() -> void:
	world_view.cancel_gesture()
	refresh_priorities()
	_priorities_dialog.popup_centered(Vector2i(420, 450))

func refresh_priorities() -> void:
	var counts := colony.role_counts()
	for role in Colony.WORK_ROLES:
		priority_pickers[role].select(colony.work_priority(role))
		priority_counts[role].text = tr("ASSIGNED_COUNT") % int(counts.get(role, 0))
	_priorities_summary.text = tr("PRIORITY_SUMMARY") % [int(counts.get("idle", 0)), colony.expedition_size] + "\n" + tr("BEHAVIOR_" + colony.behavior_status().to_upper())

func dialog_button(key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.custom_minimum_size = Vector2(0, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func():
		var parent := button.get_parent()
		while parent != null:
			if parent is TouchScroll and not parent.activation_allowed():
				return
			parent = parent.get_parent()
		action.call())
	return button

func build_settings_dialog() -> void:
	backup_menu = ColonyBackupMenu.new()
	backup_menu.controller = self
	add_child(backup_menu)
	_settings_dialog = AcceptDialog.new()
	_settings_dialog.title = tr("SETTINGS")
	_settings_dialog.ok_button_text = tr("CLOSE")
	_settings_dialog.min_size = Vector2i(420, 620)
	add_child(_settings_dialog)
	_settings_dialog.get_label().hide()
	_settings_scroll = TouchScroll.new()
	_settings_scroll.position = Vector2(16, 12)
	_settings_scroll.size = Vector2(388, 540)
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.follow_focus = true
	_settings_dialog.add_child(_settings_scroll)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 364
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	_settings_scroll.add_child(content)
	text_size_button = dialog_button("UI_TEXT_SIZE", func(): set_large_text(not interface_preferences.large_text))
	content.add_child(text_size_button)
	var explanation := Label.new()
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.custom_minimum_size = Vector2(364, 42)
	explanation.text = tr("MUSIC_HELP")
	explanation.add_theme_font_size_override("font_size", 13)
	explanation.add_theme_color_override("font_color", muted)
	content.add_child(explanation)
	music_button = dialog_button("MUSIC_STATE", func():
		music.set_enabled(not music.enabled)
		refresh_settings())
	content.add_child(music_button)
	var volume_row := HBoxContainer.new()
	volume_row.custom_minimum_size.y = 44
	volume_row.add_theme_constant_override("separation", 12)
	content.add_child(volume_row)
	_volume_label = Label.new()
	_volume_label.custom_minimum_size = Vector2(112, 44)
	_volume_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_volume_label.add_theme_font_size_override("font_size", 14)
	volume_row.add_child(_volume_label)
	volume_slider = HSlider.new()
	volume_slider.min_value = 0
	volume_slider.max_value = 1
	volume_slider.step = 0.05
	volume_slider.custom_minimum_size = Vector2(220, 44)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.value_changed.connect(func(value):
		music.set_volume(value)
		refresh_settings())
	volume_row.add_child(volume_slider)
	var saves := HBoxContainer.new()
	saves.add_theme_constant_override("separation", 12)
	content.add_child(saves)
	saves.add_child(dialog_button("SAVE", func():
		var result := save_current()
		_settings_status.text = tr("SAVED" if result == OK else "SAVE_FAILED")
		show_notice("SAVED" if result == OK else "SAVE_FAILED")))
	saves.add_child(dialog_button("LOAD", func():
		_settings_dialog.hide()
		restore_colony(false)))
	content.add_child(dialog_button("BACKUP_TITLE", func():
		_settings_dialog.hide()
		backup_menu.open()))
	content.add_child(dialog_button("NEW_COLONY", func():
		_settings_dialog.hide()
		_new_dialog.popup_centered(Vector2i(420, 210))))
	content.add_child(dialog_button("AWAY_REPORT", func():
		_settings_dialog.hide()
		show_away_report()))
	content.add_child(dialog_button("GUIDE_TITLE",func():
		_settings_dialog.hide()
		open_guide()))
	_settings_status = Label.new()
	_settings_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_status.add_theme_font_size_override("font_size", 12)
	_settings_status.add_theme_color_override("font_color", muted)
	_settings_status.custom_minimum_size.y = 24
	content.add_child(_settings_status)

func open_settings() -> void:
	world_view.cancel_gesture()
	refresh_settings()
	_settings_status.text = ""
	_settings_dialog.popup_centered(Vector2i(420, 620))

func set_large_text(value: bool) -> void:
	interface_preferences.large_text = value
	interface_preferences.apply(self)
	refresh_settings()
	if not interface_preferences.save_preferences():
		_settings_status.text = tr("UI_PREFS_SAVE_FAILED")

func refresh_settings() -> void:
	text_size_button.text = tr("UI_TEXT_SIZE") % tr("UI_TEXT_LARGE" if interface_preferences.large_text else "UI_TEXT_STANDARD")
	if music == null:
		return
	music_button.text = tr("MUSIC_STATE") % tr("ON" if music.enabled else "OFF")
	volume_slider.set_value_no_signal(music.volume_linear)
	_volume_label.text = tr("MUSIC_VOLUME") % int(round(music.volume_linear * 100))

func build_brood_dialog() -> void:
	_brood_dialog = AcceptDialog.new()
	_brood_dialog.title = tr("BROOD_TITLE")
	_brood_dialog.ok_button_text = tr("CLOSE")
	_brood_dialog.min_size = Vector2i(420, 584)
	add_child(_brood_dialog)
	_brood_dialog.get_label().hide()
	var content := VBoxContainer.new()
	content.position = Vector2(16, 12)
	content.size = Vector2(388, 506)
	content.add_theme_constant_override("separation", 10)
	_brood_dialog.add_child(content)
	_brood_help = Label.new()
	_brood_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brood_help.custom_minimum_size = Vector2(388, 54)
	_brood_help.add_theme_font_size_override("font_size", 13)
	_brood_help.add_theme_color_override("font_color", muted)
	content.add_child(_brood_help)
	_brood_scroll = TouchScroll.new()
	_brood_scroll.custom_minimum_size = Vector2(388, 420)
	_brood_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_brood_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_brood_scroll.follow_focus = true
	content.add_child(_brood_scroll)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 10)
	_brood_scroll.add_child(cards)
	for kind in Colony.CASTES:
		var card := Button.new()
		card.custom_minimum_size = Vector2(374, 132)
		card.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		card.add_theme_stylebox_override("normal", NestUIArt.panel("paper_light"))
		card.add_theme_stylebox_override("hover", NestUIArt.panel("paper_selected"))
		card.add_theme_stylebox_override("pressed", NestUIArt.panel("paper_selected"))
		card.add_theme_stylebox_override("disabled", NestUIArt.panel("paper"))
		card.toggle_mode = true
		card.pressed.connect(func(): choose_brood_caste(kind))
		cards.add_child(card)
		caste_buttons[kind] = card
		var preview := TextureRect.new()
		preview.texture = PixelAnt.caste_frames(kind)[PixelAnt.WALK_FRAMES]
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.position = Vector2(12, 33)
		preview.size = Vector2(74, 54)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(preview)
		var name_label := Label.new()
		name_label.position = Vector2(96, 10)
		name_label.add_theme_font_size_override("font_size", 16)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(name_label)
		var description := Label.new()
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.position = Vector2(96, 36)
		description.size = Vector2(274, 64)
		description.text = tr("CASTE_" + kind.to_upper() + "_HELP")
		description.add_theme_font_size_override("font_size", 13)
		description.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(description)
		var details := Label.new()
		details.position = Vector2(96, 109)
		details.add_theme_font_size_override("font_size", 12)
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(details)
		_caste_labels[kind] = {"name": name_label, "details": details}
	refresh_brood()

func open_brood() -> void:
	world_view.cancel_gesture()
	refresh_brood()
	_brood_dialog.popup_centered(Vector2i(420, 584))

func refresh_brood() -> void:
	var counts := colony.caste_counts()
	_brood_help.text = tr("BROOD_HELP") + "\n" + tr("COLONY_FULL" if colony.workers + colony.brood.size() >= colony.population_capacity() else "SPECIALISTS_READY" if colony.can_raise_caste("nurse") else "SPECIALISTS_LOCKED")
	brood_button.text = tr("BROOD_CHOICE") % tr("CASTE_" + colony.selected_brood_caste.to_upper())
	for kind in Colony.CASTES:
		var developing := 0
		for item in colony.brood:
			if item.get("caste", "worker") == kind:
				developing += 1
		var can_raise := colony.can_raise_caste(kind)
		var selected: bool = colony.selected_brood_caste == kind
		var card: Button = caste_buttons[kind]
		card.disabled = not can_raise
		card.set_pressed_no_signal(selected)
		card.modulate = Color.WHITE if can_raise else Color("c5c0ae")
		_caste_labels[kind].name.text = tr("CASTE_COST") % [tr("CASTE_" + kind.to_upper()), colony.brood_caste_cost(kind)]
		_caste_labels[kind].details.text = tr("CASTE_COUNTS") % [int(counts.get(kind, 0)), developing] + (" · " + tr("SELECTED") if selected else "")

func choose_brood_caste(kind: String) -> void:
	if not _brood_scroll.activation_allowed() or not colony.set_brood_caste(kind):
		return
	save_current()
	refresh_brood()
	_brood_dialog.hide()
	display_notice(tr("BROOD_SELECTED") % tr("CASTE_" + kind.to_upper()))

func toggle_assignment_mode() -> void:
	colony.set_assignment_mode(not colony.assignment_manual)
	assignment_mode_button.text = tr("WORK_MODE") % tr("MODE_MANUAL" if colony.assignment_manual else "MODE_AUTO")
	if _assignment_dialog.visible:
		refresh_assignments()
	save_current()

func build_assignments_dialog() -> void:
	_assignment_dialog = AcceptDialog.new()
	_assignment_dialog.title = tr("ASSIGN_ANTS")
	_assignment_dialog.ok_button_text = tr("CLOSE")
	_assignment_dialog.min_size = Vector2i(420, 600)
	add_child(_assignment_dialog)
	_assignment_dialog.get_label().hide()
	var content := VBoxContainer.new()
	content.position = Vector2(16, 12)
	content.size = Vector2(388, 520)
	content.add_theme_constant_override("separation", 10)
	_assignment_dialog.add_child(content)
	var help := Label.new()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(388, 62)
	help.text = tr("ASSIGNMENT_HELP")
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", muted)
	content.add_child(help)
	_assignment_mode_control = dialog_button("WORK_MODE", toggle_assignment_mode)
	content.add_child(_assignment_mode_control)
	_assignment_summary = Label.new()
	_assignment_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_assignment_summary.custom_minimum_size = Vector2(388, 38)
	_assignment_summary.add_theme_font_size_override("font_size", 14)
	content.add_child(_assignment_summary)
	_assignment_scroll = TouchScroll.new()
	_assignment_scroll.custom_minimum_size = Vector2(388, 330)
	_assignment_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_assignment_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_assignment_scroll.follow_focus = true
	content.add_child(_assignment_scroll)
	_assignment_roster = VBoxContainer.new()
	_assignment_roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_assignment_roster.add_theme_constant_override("separation", 6)
	_assignment_scroll.add_child(_assignment_roster)

func open_assignments(slot: int) -> void:
	if not room_is_complete(slot):
		return
	_assignment_room = slot
	_inspector_dialog.hide()
	world_view.cancel_gesture()
	rebuild_assignment_roster()
	refresh_assignments()
	_assignment_dialog.popup_centered(Vector2i(420, 600))

func rebuild_assignment_roster() -> void:
	for child in _assignment_roster.get_children():
		_assignment_roster.remove_child(child)
		child.queue_free()
	assignment_checkboxes.clear()
	if colony.agents.is_empty():
		var empty := Label.new()
		empty.text = tr("ASSIGNMENT_EMPTY")
		empty.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(374, 60)
		_assignment_roster.add_child(empty)
	for agent in colony.agents:
		var ant_id := int(agent.id)
		var checkbox := CheckBox.new()
		checkbox.custom_minimum_size = Vector2(374, 80)
		checkbox.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		checkbox.add_theme_font_size_override("font_size", 14)
		checkbox.add_theme_color_override("font_color", ink)
		checkbox.add_theme_color_override("font_hover_color", ink)
		checkbox.add_theme_color_override("font_pressed_color", ink)
		checkbox.add_theme_stylebox_override("normal", NestUIArt.panel("paper_light"))
		checkbox.add_theme_stylebox_override("hover", NestUIArt.panel("paper_selected"))
		checkbox.add_theme_stylebox_override("pressed", NestUIArt.panel("paper_selected"))
		checkbox.toggled.connect(func(checked):
			if not _assignment_scroll.activation_allowed():
				refresh_assignments()
				return
			if checked:
				if colony.assign_agent_to_room(ant_id, _assignment_room):
					colony.set_assignment_mode(true)
			else:
				colony.unassign_agent(ant_id)
			refresh_assignments()
			save_current())
		_assignment_roster.add_child(checkbox)
		assignment_checkboxes[ant_id] = checkbox
	interface_preferences.apply(self)

func refresh_assignments() -> void:
	if assignment_checkboxes.size() != colony.agents.size() or colony.agents.any(func(agent): return not assignment_checkboxes.has(int(agent.id))):
		rebuild_assignment_roster()
	var reserved := 0
	for agent in colony.agents:
		var checkbox: CheckBox = assignment_checkboxes[int(agent.id)]
		var checked := int(agent.get("assigned_room", -1)) == _assignment_room
		checkbox.set_pressed_no_signal(checked)
		checkbox.disabled = not colony.can_assign_agent_to_room(int(agent.id), _assignment_room)
		if checked:
			reserved += 1
		var caste_name := tr("CASTE_" + str(agent.get("caste", "worker")).to_upper())
		var reservation := tr("ANT_RESERVED") % tr(colony.assignment_room_kind(agent)) if int(agent.get("assigned_room", -1)) >= 0 else tr("ANT_UNRESERVED")
		checkbox.text = tr("ANT_NUMBER") % [caste_name, int(agent.id)] + "\n" + reservation + "\n" + task_text(agent)
	_assignment_mode_control.text = tr("WORK_MODE") % tr("MODE_MANUAL" if colony.assignment_manual else "MODE_AUTO")
	assignment_mode_button.text = _assignment_mode_control.text
	var room := colony.room_at(_assignment_room)
	_assignment_dialog.title = tr("ASSIGN_TO_ROOM") % tr(room.get("kind", "CHAMBER"))
	_assignment_summary.text = tr("ASSIGNMENT_SUMMARY") % [reserved, room_workers_present(_assignment_room)] + "\n" + tr("ASSIGNMENT_MANUAL_NOTE" if colony.assignment_manual else "ASSIGNMENT_AUTO_NOTE")

func build_guide_dialog() -> void:
	_guide_dialog = AcceptDialog.new()
	_guide_dialog.title = tr("GUIDE_TITLE")
	_guide_dialog.ok_button_text = tr("CLOSE")
	_guide_dialog.min_size = Vector2i(420,620)
	add_child(_guide_dialog)
	_guide_dialog.get_label().hide()
	_guide_scroll = TouchScroll.new()
	_guide_scroll.position = Vector2(16,12)
	_guide_scroll.size = Vector2(388,540)
	_guide_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_guide_dialog.add_child(_guide_scroll)
	var sections := VBoxContainer.new()
	sections.custom_minimum_size.x = 366
	sections.add_theme_constant_override("separation",14)
	_guide_scroll.add_child(sections)
	for topic in ["CONTROLS","QUESTS","RESOURCES","FUNGUS","SURFACE","ROOMS","CASTES","WORK","SURVIVAL","SAVING"]:
		var heading := Label.new()
		heading.text = tr("GUIDE_"+topic+"_TITLE")
		heading.add_theme_font_size_override("font_size",17)
		sections.add_child(heading)
		var explanation := Label.new()
		explanation.custom_minimum_size.x = 360
		explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		explanation.add_theme_font_size_override("font_size",14)
		explanation.text = tr("GUIDE_"+topic)
		if topic == "ROOMS":
			for kind in Colony.ROOM_TYPES:
				explanation.text += "\n\n"+tr(kind)+"\n"+room_cost_text(kind)+"\n"+room_help(kind,false)
		if topic == "CASTES":
			for kind in Colony.CASTES:
				explanation.text += "\n\n"+tr("CASTE_"+kind.to_upper())+"\n"+tr("CASTE_"+kind.to_upper()+"_HELP")
		sections.add_child(explanation)

func open_guide() -> void:
	world_view.cancel_gesture()
	_guide_scroll.scroll_vertical = 0
	_guide_dialog.popup_centered(Vector2i(420,620))

func quest_label(size_: int, width: float = 370) -> Label:
	var label := Label.new()
	label.custom_minimum_size.x = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",size_)
	label.add_theme_color_override("font_color",ink)
	return label

func build_quest_dialog() -> void:
	_quest_dialog = AcceptDialog.new()
	_quest_dialog.title = tr("QUESTS")
	_quest_dialog.ok_button_text = tr("CLOSE")
	_quest_dialog.min_size = Vector2i(420,620)
	add_child(_quest_dialog)
	_quest_dialog.get_label().hide()
	_quest_scroll = TouchScroll.new()
	_quest_scroll.position = Vector2(16,12)
	_quest_scroll.size = Vector2(388,540)
	_quest_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_quest_dialog.add_child(_quest_scroll)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 370
	content.add_theme_constant_override("separation",14)
	_quest_scroll.add_child(content)
	_quest_heading = quest_label(20)
	content.add_child(_quest_heading)
	_quest_body = quest_label(15)
	content.add_child(_quest_body)
	_quest_reason = quest_label(14)
	_quest_reason.add_theme_color_override("font_color", muted)
	content.add_child(_quest_reason)
	_quest_progress = quest_label(14)
	content.add_child(_quest_progress)
	_quest_bar = ProgressBar.new()
	_quest_bar.custom_minimum_size = Vector2(370,18)
	_quest_bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("ded8b9")
	track.set_corner_radius_all(8)
	track.border_color = Color("b6b995")
	track.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("58a964")
	fill.set_corner_radius_all(8)
	fill.border_color = Color("308262")
	fill.set_border_width_all(1)
	_quest_bar.add_theme_stylebox_override("background",track)
	_quest_bar.add_theme_stylebox_override("fill",fill)
	content.add_child(_quest_bar)
	_quest_reward = quest_label(16)
	content.add_child(_quest_reward)
	_quest_claim = Button.new()
	_quest_claim.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	_quest_claim.custom_minimum_size = Vector2(370,48)
	_quest_claim.add_theme_font_size_override("font_size",16)
	_quest_claim.pressed.connect(claim_current_quest)
	content.add_child(_quest_claim)
	_quest_action = dialog_button("QUEST_ACTION",open_guidance_action)
	content.add_child(_quest_action)
	_quest_hint = quest_label(13)
	_quest_hint.add_theme_color_override("font_color",muted)
	content.add_child(_quest_hint)
	content.add_child(HSeparator.new())
	_quest_history_toggle = dialog_button("QUEST_SHOW_PATH",toggle_quest_history)
	content.add_child(_quest_history_toggle)
	_quest_history = VBoxContainer.new()
	_quest_history.add_theme_constant_override("separation",12)
	_quest_history.hide()
	content.add_child(_quest_history)
	for quest in colony.quest_list():
		var row := quest_label(13)
		_quest_rows.append(row)
		_quest_history.add_child(row)
	_quest_bonus_toggle = dialog_button("QUEST_BONUS_TITLE",toggle_bonus_quest)
	content.add_child(_quest_bonus_toggle)
	_quest_bonus = VBoxContainer.new()
	_quest_bonus.add_theme_constant_override("separation",12)
	_quest_bonus.hide()
	content.add_child(_quest_bonus)
	_quest_bonus_body = quest_label(14)
	_quest_bonus.add_child(_quest_bonus_body)
	_quest_bonus_action = dialog_button("QUEST_BUILD_PROCESSING",open_bonus_quest_action)
	_quest_bonus.add_child(_quest_bonus_action)
	_quest_bonus_claim = dialog_button("QUEST_CLAIM",claim_bonus_quest)
	_quest_bonus.add_child(_quest_bonus_claim)
	refresh_quest_button()

func refresh_quest_button() -> void:
	var quest := colony.quest_status()
	var bonus: Dictionary = colony.call("bonus_quest_status") if colony.has_method("bonus_quest_status") else {}
	if quest.completed and not quest.all_claimed:
		quest_button.text = tr("QUEST_BUTTON_READY") % int(quest.reward)
	elif bonus.get("can_claim",false):
		quest_button.text = tr("QUEST_BUTTON_BONUS") % int(bonus.reward)
	elif quest.all_claimed:
		quest_button.text = tr("QUEST_BUTTON_COMPLETE")
	else:
		quest_button.text = tr("QUEST_BUTTON_PROGRESS") % [int(quest.index)+1, int(quest.total)]
	var claimable: bool = quest.can_claim or bonus.get("can_claim", false)
	if not quest_button.has_meta("claimable") or quest_button.get_meta("claimable") != claimable:
		quest_button.set_meta("claimable", claimable)
		NestUIArt.accent(quest_button, "honey" if claimable else "pine")
	quest_button.tooltip_text = tr(quest.title_key)

func open_quests() -> void:
	world_view.cancel_gesture()
	_quest_scroll.scroll_vertical = 0
	refresh_quests()
	_quest_dialog.popup_centered(Vector2i(420,620))
	if colony.has_method("bonus_quest_status") and colony.call("bonus_quest_status").get("can_claim",false):
		_quest_bonus.show()
		if not colony.quest_status().can_claim:
			_reveal_bonus.call_deferred()

func _reveal_bonus() -> void:
	if _quest_dialog.visible:
		_quest_scroll.ensure_control_visible(_quest_bonus)

func refresh_quests() -> void:
	var quest := colony.quest_status()
	_quest_heading.text = tr(quest.title_key)
	_quest_body.text = tr(quest.body_key)
	var guidance := ColonyGuidance.describe(colony, paused)
	_quest_reason.text = tr(guidance.text_key)
	if not guidance.values.is_empty():
		_quest_reason.text = _quest_reason.text % guidance.values
	_quest_progress.text = tr("QUEST_PATH_COMPLETE") if quest.all_claimed else tr("QUEST_PROGRESS") % [int(quest.progress),int(quest.target)]
	_quest_bar.visible = not quest.all_claimed
	_quest_bar.max_value = maxi(1,int(quest.target))
	_quest_bar.value = int(quest.progress)
	_quest_reward.visible = not quest.all_claimed
	_quest_reward.text = tr("QUEST_REWARD") % int(quest.reward)
	_quest_claim.visible = not quest.all_claimed and quest.completed
	_quest_claim.disabled = not quest.can_claim
	_quest_claim.text = tr("QUEST_CLAIM") % int(quest.reward)
	_quest_action.visible = guidance.action != "quests"
	_quest_action.text = quest_action_text(str(quest.id)) if guidance.action == "quest" else tr(guidance.action_text_key)
	_quest_hint.visible = not quest.all_claimed
	_quest_hint.text = tr("QUEST_WALLET_FULL") if quest.completed and not quest.can_claim else tr("QUEST_READY_HINT") if quest.completed else tr("QUEST_WORK_HINT")
	var history := colony.quest_list()
	for i in mini(history.size(),_quest_rows.size()):
		var item: Dictionary = history[i]
		var state: String = "QUEST_PATH_CLAIMED" if item.claimed else "QUEST_PATH_CURRENT" if i == int(quest.index) else "QUEST_PATH_LOCKED"
		_quest_rows[i].text = tr(state) % tr(item.title_key)
		_quest_rows[i].add_theme_color_override("font_color",muted if item.claimed or i > int(quest.index) else ink)
	refresh_bonus_quest()
	refresh_quest_button()

func claim_current_quest() -> bool:
	if not _quest_scroll.activation_allowed():
		return false
	var claimed := colony.claim_quest()
	if claimed:
		save_current()
		show_notice("QUEST_REWARD_CLAIMED")
	refresh_quests()
	return claimed

func build_catalog_dialog() -> void:
	_build_catalog_dialog = AcceptDialog.new()
	_build_catalog_dialog.title = tr("BUILD_CATALOG_TITLE")
	_build_catalog_dialog.ok_button_text = tr("CLOSE")
	_build_catalog_dialog.min_size = Vector2i(420,620)
	add_child(_build_catalog_dialog)
	_build_catalog_dialog.get_label().hide()
	var content := VBoxContainer.new()
	content.position = Vector2(16,12)
	content.size = Vector2(388,540)
	content.add_theme_constant_override("separation",10)
	_build_catalog_dialog.add_child(content)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation",10)
	content.add_child(tools)
	catalog_inspect_button = dialog_button("INSPECT_ACTION",func(): select_catalog_tool(0))
	catalog_connect_button = dialog_button("CONNECT_ROOMS",func(): select_catalog_tool(Colony.ROOM_TYPES.size()+1))
	tools.add_child(catalog_inspect_button)
	tools.add_child(catalog_connect_button)
	var help := quest_label(13)
	help.text = tr("BUILD_CATALOG_HELP")
	content.add_child(help)
	_build_catalog_scroll = TouchScroll.new()
	_build_catalog_scroll.custom_minimum_size = Vector2(388,442)
	_build_catalog_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(_build_catalog_scroll)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation",10)
	_build_catalog_scroll.add_child(cards)
	for kind in Colony.ROOM_TYPES:
		var card := Button.new()
		card.custom_minimum_size = Vector2(370,172)
		card.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		card.add_theme_stylebox_override("normal",NestUIArt.panel("paper_light"))
		card.add_theme_stylebox_override("hover",NestUIArt.panel("paper_selected"))
		card.add_theme_stylebox_override("pressed",NestUIArt.panel("paper_selected"))
		card.pressed.connect(func(): select_catalog_room(kind))
		cards.add_child(card)
		build_catalog_cards[kind] = card
		var prop := AtlasTexture.new()
		prop.atlas = NestRenderer.CHAMBER_PROPS
		prop.region = NestRenderer.chamber_prop_cell(NestRenderer.CATALOG_PROPS[kind])
		NestUIArt.sprite(card, prop, Rect2(320, 4, 44, 33))
		var title := quest_label(18,260)
		title.add_theme_font_override("font", font)
		title.text = tr(kind)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(title)
		var cost := quest_label(14,340)
		cost.add_theme_color_override("font_color", Color("236544"))
		cost.text = room_cost_text(kind)
		cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cost)
		var description := quest_label(15,340)
		description.text = tr(kind+"_HELP")
		description.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(description)

func open_build_catalog() -> void:
	world_view.cancel_gesture()
	_build_catalog_scroll.scroll_vertical = 0
	_build_catalog_dialog.popup_centered(Vector2i(420,620))

func select_catalog_tool(index: int) -> void:
	_build_catalog_dialog.hide()
	choose_room(index,false)

func select_catalog_room(kind: String) -> void:
	if not _build_catalog_scroll.activation_allowed():
		return
	_build_catalog_dialog.hide()
	choose_room(Colony.ROOM_TYPES.find(kind)+1,false)

func toggle_quest_history() -> void:
	if not _quest_scroll.activation_allowed():
		return
	_quest_history.visible = not _quest_history.visible
	_quest_history_toggle.text = tr("QUEST_HIDE_PATH" if _quest_history.visible else "QUEST_SHOW_PATH")

func quest_room_action(id: String) -> String:
	match id:
		"nursery": return "NURSERY_ROOM"
		"pantry": return "PANTRY_ROOM"
		"living": return "LIVING_ROOM"
		"garden": return "FUNGUS_FARM"
		"rearing": return "REARING_ROOM"
		"first_miner": return "REARING_ROOM" if colony.completed("REARING_ROOM") == 0 else ""
		"thriving","rooted","woodland_colony":
			var target := 25 if id == "thriving" else 50 if id == "rooted" else Colony.MAX_POPULATION
			return "LIVING_ROOM" if colony.population_capacity() < target else ""
	return ""

func quest_action_text(id: String) -> String:
	var room := quest_room_action(id)
	if room != "":
		return tr("QUEST_ACTION_BUILD") % tr(room)
	match id:
		"safe_chamber": return tr("QUEST_ACTION_QUEEN")
		"first_worker": return tr("QUEST_ACTION_QUEEN")
		"first_delivery": return tr("QUEST_ACTION_FORAGING")
		"harvest": return tr("QUEST_ACTION_GARDEN")
		"first_miner": return tr("QUEST_ACTION_MINER")
	return tr("QUEST_ACTION_COLONY")

func open_quest_action() -> void:
	if not _quest_scroll.activation_allowed():
		return
	var quest := colony.quest_status()
	if quest.all_claimed or quest.completed:
		return
	_quest_dialog.hide()
	var room := quest_room_action(str(quest.id))
	if room != "":
		select_tab("build")
		choose_room(Colony.ROOM_TYPES.find(room)+1)
		return
	match str(quest.id):
		"safe_chamber","first_worker":
			select_tab("build")
			choose_room(0,false)
			world_view.reset_camera()
			open_inspector("queen",0)
		"first_miner":
			select_tab("colony")
			open_brood()
		_:
			select_tab("colony")
			open_priorities()

func toggle_bonus_quest() -> void:
	if not _quest_scroll.activation_allowed():
		return
	_quest_bonus.visible = not _quest_bonus.visible

func refresh_bonus_quest() -> void:
	if not colony.has_method("bonus_quest_status"):
		_quest_bonus_toggle.hide()
		_quest_bonus.hide()
		return
	var bonus: Dictionary = colony.call("bonus_quest_status")
	_quest_bonus_toggle.show()
	_quest_bonus_toggle.text = tr("QUEST_BONUS_READY") if bonus.can_claim else tr("QUEST_BONUS_TITLE")
	_quest_bonus_toggle.modulate = Color("d7e9a9") if bonus.can_claim else Color.WHITE
	_quest_bonus_body.text = tr(bonus.title_key)+"\n\n"+tr(bonus.body_key)+"\n\n"+tr("QUEST_PROGRESS") % [int(bonus.progress),int(bonus.target)]
	if bonus.claimed:
		_quest_bonus_body.text += "\n\n"+tr("QUEST_BONUS_DONE")
	elif bonus.completed and not bonus.can_claim:
		_quest_bonus_body.text += "\n\n"+tr("QUEST_WALLET_FULL")
	_quest_bonus_claim.text = tr("QUEST_CLAIM") % int(bonus.reward)
	_quest_bonus_claim.visible = bonus.completed and not bonus.claimed
	_quest_bonus_claim.disabled = not bonus.can_claim
	_quest_bonus_action.visible = not bonus.completed
	_quest_bonus_action.text = tr("QUEST_BUILD_PROCESSING") if colony.completed("PROCESSING_ROOM") == 0 else tr("TAB_EXPEDITION")

func claim_bonus_quest() -> void:
	if not _quest_scroll.activation_allowed() or not colony.has_method("claim_bonus_quest"):
		return
	if bool(colony.call("claim_bonus_quest")):
		save_current()
		show_notice("QUEST_BONUS_CLAIMED")
	refresh_quests()

func open_bonus_quest_action() -> void:
	if not _quest_scroll.activation_allowed():
		return
	_quest_dialog.hide()
	if colony.completed("PROCESSING_ROOM") == 0:
		select_tab("build")
		choose_room(Colony.ROOM_TYPES.find("PROCESSING_ROOM")+1)
	else:
		select_tab("expedition")

func visual_haul_progress() -> float:
	var value = colony.get("carcass_haul")
	if not value is Dictionary or value.is_empty():
		return 0.0
	var current: Dictionary = value
	var progress := float(current.get("progress",0))
	if have_previous and not previous_haul.is_empty() and previous_haul.get("serial") == current.get("serial") and previous_haul.get("slot") == current.get("slot") and previous_haul.get("path") == current.get("path"):
		return lerpf(float(previous_haul.get("progress",progress)),progress,visual_alpha())
	return progress

func haul_status_text() -> String:
	var haul := colony.haul_status()
	var reason := str(haul.get("wait_reason",""))
	if reason != "" and (reason != "waiting_team" or haul.phase != "gathering"):
		return tr("HAUL_STATUS_"+reason.to_upper())
	match str(haul.phase):
		"gathering": return tr("HAUL_STATUS_GATHERING") % [int(haul.ready),int(haul.required)]
		"moving": return tr("HAUL_STATUS_MOVING") % int(float(haul.progress)*100)
		"waiting": return tr("HAUL_STATUS_WAITING_TEAM")
	return tr("HAUL_STATUS_NONE")

func build_follow_controls() -> void:
	follow_panel = panel_at(Rect2(16, 222, 448, 58), "paper_light")
	follow_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	follow_label = Label.new()
	follow_label.position = Vector2(10, 5)
	follow_label.size = Vector2(302, 48)
	follow_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	follow_label.add_theme_font_size_override("font_size", 13)
	follow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	follow_panel.add_child(follow_label)
	follow_label.minimum_size_changed.connect(func():
		follow_label.size.y = maxf(48, follow_label.get_minimum_size().y)
		follow_panel.size.y = follow_label.size.y + 10)
	follow_stop_button = dialog_button("FOLLOW_STOP_SHORT", func():
		world_view.stop_following()
		refresh_follow_controls())
	follow_stop_button.position = Vector2(322, 5)
	follow_stop_button.size = Vector2(116, 48)
	follow_stop_button.tooltip_text = tr("FOLLOW_STOP")
	follow_panel.add_child(follow_stop_button)
	follow_panel.hide()

func follow_inspected_ant() -> void:
	if inspector_kind != "worker":
		return
	if world_view.followed_ant_id == inspector_id:
		world_view.stop_following()
	else:
		update_actor_motion(0)
		if not world_view.follow_ant(inspector_id):
			return
	_inspector_dialog.hide()
	refresh_follow_controls()

func refresh_follow_controls() -> void:
	var id := world_view.followed_ant_id
	follow_panel.visible = id >= 0
	if id < 0:
		return
	for agent in colony.agents:
		if int(agent.id) == id:
			follow_label.text = tr("FOLLOW_STATUS") % [tr("CASTE_" + str(agent.caste).to_upper()), id, task_text(agent)]
			return

func open_guidance_action() -> void:
	if not _quest_scroll.activation_allowed():
		return
	# Re-evaluate on click: the colony may have progressed while this is open.
	var guidance := ColonyGuidance.describe(colony, paused)
	match str(guidance.action):
		"resume":
			paused = false
			save_current()
			refresh_quests()
		"quest":
			open_quest_action()
		"foraging":
			_quest_dialog.hide()
			select_tab("colony")
			open_priorities()
		"surface":
			_quest_dialog.hide()
			select_tab("build")
			choose_room(0, false)
			world_view.fit_world()
			open_inspector("surface", int(guidance.source_id))
		"food":
			_quest_dialog.hide()
			open_inspector("supplies", 0)
		_:
			refresh_quests()
