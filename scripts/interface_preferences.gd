class_name InterfacePreferences
extends RefCounted

const PREFS_PATH := "user://interface_settings.json"
const LARGE_SCALE := 1.25
var large_text := false

func load_preferences(path: String = PREFS_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return false
	var version = data.get("version")
	if not version is float or version != 1.0 or not data.get("large_text") is bool:
		return false
	large_text = data.large_text
	return true

func save_preferences(path: String = PREFS_PATH) -> bool:
	return Colony.write_snapshot_file(path, JSON.stringify({"version": 1, "large_text": large_text})) == OK

func font_size(base: int) -> int:
	return int(round(base * LARGE_SCALE)) if large_text else base

# Scales the base size further when the control draws with the pixel font.
func _sized(node: Node, base: int) -> int:
	return NestUIArt.pixel_size(base) if node.get_theme_font("font") == NestUIArt.pixel_font() else base

func apply(controller: Control) -> void:
	_apply_fonts(controller, controller)
	# The wordmark and compact numeric cards share fixed rows. Grow reading
	# text without moving the map or allowing those rows to overlap.
	for key in controller.labels:
		var label: Label = controller.labels[key]
		var base := int(label.get_meta("standard_font_size", label.get_theme_font_size("font_size")))
		if key == "TITLE" or key == "notice":
			label.add_theme_font_size_override("font_size", _sized(label, base))
		elif key in ["conditions", "status", "expedition_info"]:
			label.add_theme_font_size_override("font_size", 16 if large_text else base)
		elif str(key).begins_with("stat_title_"):
			label.add_theme_font_size_override("font_size", 15 if large_text else base)
		elif str(key).begins_with("stat_value_"):
			label.add_theme_font_size_override("font_size", _sized(label, 23 if large_text else base))
	# Their longest values (bonus reward, four-digit balance, 16× and
	# prices including upkeep) can appear long after preferences were set.
	controller.quest_button.add_theme_font_size_override("font_size", _sized(controller.quest_button, 16))
	controller.fungus_button.add_theme_font_size_override("font_size", _sized(controller.fungus_button, 16))
	controller.speed_button.add_theme_font_size_override("font_size", _sized(controller.speed_button, 18))
	controller.build_catalog_button.add_theme_font_size_override("font_size", _sized(controller.build_catalog_button, 22 if large_text else 19))
	controller.refresh_placement_controls()
	for card in controller.caste_buttons.values():
		card.custom_minimum_size.y = 164 if large_text else 132
		for child in card.get_children():
			if child is Label and child.autowrap_mode != TextServer.AUTOWRAP_OFF:
				child.size.y = 94 if large_text else 64
			elif child is Label and child.position.y >= 100:
				child.position.y = 139 if large_text else 109
	for card in controller.build_catalog_cards.values():
		# Measure the actual wrapped rows again whenever the player changes text size.
		var top := 7.0
		for child in card.get_children():
			if child is Label:
				child.position = Vector2(14, top)
				child.size = Vector2(child.custom_minimum_size.x, child.get_minimum_size().y)
				top += child.size.y + 4
		card.custom_minimum_size.y = top + 8
	controller._brood_scroll.custom_minimum_size.y = 400 if large_text else 420
	controller._assignment_scroll.custom_minimum_size.y = 300 if large_text else 330
	controller._build_catalog_scroll.custom_minimum_size.y = 390 if large_text else 442
	controller._priorities_dialog.min_size = Vector2i(420, 550 if large_text else 450)
	controller._inspector_dialog.min_size = Vector2i(420, 560) if large_text else Vector2i.ZERO
	controller.backup_menu.dialog.min_size = Vector2i(400, 480 if large_text else 390)

func _apply_fonts(node: Node, controller: Control) -> void:
	if node == controller.world_view:
		return
	if node is Label or node is Button or node is PopupMenu:
		if not node.has_meta("standard_font_size"):
			node.set_meta("standard_font_size", node.get_theme_font_size("font_size"))
		var base := int(node.get_meta("standard_font_size"))
		var wanted := _sized(node, font_size(base))
		if node is Button and node.get_parent() == controller and not node.text.is_empty():
			# Fixed HUD buttons retain their hit areas. Use the largest readable
			# size that fits their existing width rather than truncating an action.
			var padding: float = node.get_theme_stylebox("normal").get_minimum_size().x
			var available: float = node.size.x - padding
			while wanted > base and node.get_theme_font("font").get_multiline_string_size(node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, wanted).x > available:
				wanted -= 1
		node.add_theme_font_size_override("font_size", wanted)
		if node is Button and node.get_parent() != controller:
			if not node.has_meta("standard_minimum_height"):
				node.set_meta("standard_minimum_height", node.custom_minimum_size.y)
			var base_height := float(node.get_meta("standard_minimum_height"))
			node.custom_minimum_size.y = maxf(base_height, 48.0) if large_text else base_height
	for child in node.get_children(true):
		_apply_fonts(child, controller)
