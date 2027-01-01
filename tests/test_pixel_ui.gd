extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for kind in ["paper", "paper_light", "paper_selected", "wood", "leaf", "wood_dark"]:
		var image: Image = NestUIArt.panel(kind).texture.get_image()
		var colors := {}
		var hard := true
		var chunky := true
		for y in image.get_height():
			for x in image.get_width():
				var color := image.get_pixel(x, y)
				hard = hard and (color.a == 0.0 or color.a == 1.0)
				chunky = chunky and color == image.get_pixel(x - x % 2, y - y % 2)
				if color.a > 0.0:
					colors[color] = true
		check(hard and image.get_pixel(0, 0).a == 0.0 and image.get_pixel(image.get_width() / 2, 0).a == 1.0, kind + " frame has no hard stepped corners")
		check(chunky, kind + " frame is not drawn in 2-unit art pixels")
		check(colors.size() <= 5, kind + " frame uses " + str(colors.size()) + " colours")
	var pixel: Font = NestUIArt.pixel_font()
	var server := TextServerManager.get_primary_interface()
	var needed := "0123456789+-−×·%/:?"
	# DEPTH_HINT's arrow is the one unused string outside the font.
	for line in FileAccess.get_file_as_string("res://localization/strings.csv").split("\n"):
		if not line.begins_with("DEPTH_HINT"):
			needed += line
	var missing := {}
	for character in needed:
		if character.unicode_at(0) >= 32 and not server.font_has_char(pixel.get_rids()[0], character.unicode_at(0)):
			missing[character] = true
	check(missing.is_empty(), "Pixel font lacks " + str(missing.keys()))
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	for large in [false, true]:
		scene.interface_preferences.large_text = large
		scene.interface_preferences.apply(scene)
		await process_frame
		for text in [scene.tr("QUEST_BUTTON_READY") % 3, scene.tr("QUEST_BUTTON_BONUS") % 3, scene.tr("QUEST_BUTTON_COMPLETE"), scene.tr("QUEST_BUTTON_PROGRESS") % [10, 12, 88, 100]]:
			scene.quest_button.text = text
			scene.quest_button.size.x = 0
			check(not scene.quest_button.get_rect().intersects(scene.fungus_button.get_rect()), "Quests covers Fungus: " + text)
		for child in scene.get_children():
			if child is Button and not child.text.is_empty():
				check(child.size.y <= 48.0, "Button outgrew its row: " + child.text)
	var pixel_nodes: Array = [scene.labels.TITLE, scene.labels.stat_value_1, scene.labels.brood, scene.pause_button, scene.tab_buttons.build, scene._quest_claim, scene.text_size_button]
	for node in pixel_nodes:
		check(node.get_theme_font("font") == pixel, "Smooth font on " + str(node.text))
	var reading: Array = [scene.labels.status, scene.labels.BUILD_HINT, scene._quest_body, scene._guide_scroll.get_child(0).get_child(1), scene._report_dialog.get_label()]
	for node in reading:
		check(node.get_theme_font("font") != pixel, "Pixel font on reading text " + str(node.text))
	check(scene.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and scene._guide_dialog.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST, "Frames are smoothed on screen")
	scene.free()
	await process_frame
	if failures == 0:
		print("PASS: hard pixel frames, pixel font on headings, buttons and numbers, smooth reading text")
	quit(0 if failures == 0 else 1)
