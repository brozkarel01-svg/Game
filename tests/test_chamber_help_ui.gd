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

func expected_cost(kind: String) -> String:
	var fungus := tr("COST_FUNGUS") % scene.colony.room_fungus_cost(kind)
	var food := Colony.room_food_cost(kind)
	if food <= 0.0:
		return fungus
	return tr("COST_ROOM_FOOD") % [fungus, food, Colony.room_food_upkeep(kind)]

func check_reader(dialog: AcceptDialog, scroll: TouchScroll, action: Button) -> void:
	var body: Label = scroll.get_child(0)
	check(dialog.size.x <= 420 and dialog.size.y <= 620, "Chamber dialog %s expanded to %s" % [dialog.title, dialog.size])
	check(root.get_visible_rect().encloses(Rect2(Vector2(dialog.position),Vector2(dialog.size))), "Chamber dialog escaped the viewport")
	check(scroll.visible and not dialog.get_label().visible, "Chamber text did not use its scroll reader")
	check(body.text == dialog.dialog_text, "Visible chamber text diverged from its explanation")
	check(body.size.x <= scroll.size.x, "Chamber text is wider than its reader")
	check(body.get_visible_line_count() == body.get_line_count(), "The chamber label itself truncated lines")
	check(scroll.get_global_rect().end.y <= action.get_global_position().y, "Chamber reading area covers its action")
	check(not scene.map_input_allowed(), "Chamber explanation leaked input to the map")
	var bar := scroll.get_v_scroll_bar()
	if body.size.y > scroll.size.y:
		check(bar.max_value > bar.page, "Long chamber text cannot be scrolled")
		scroll.scroll_vertical = int(bar.max_value)
		await settle()
		check(body.get_global_rect().end.y <= scroll.get_global_rect().end.y + 1.0, "Last chamber text line is unreachable")

func run() -> void:
	root.size = Vector2i(480,900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	scene.colony.chamber_ready = true
	scene.colony.fungus = 100
	scene.colony.food = scene.colony.food_capacity()
	for index in Colony.ROOM_TYPES.size():
		check(scene.colony.plan_room(Colony.ROOM_TYPES[index],index), "Could not prepare chamber inspector")
		scene.colony.rooms[-1].progress = 1.0
	await settle()
	var snapshot: Dictionary = scene.colony.snapshot()
	var found_guide := false
	for label in scene._guide_scroll.get_child(0).get_children():
		if label is Label and label.text.contains(tr("NURSERY_ROOM_PLACEMENT")):
			found_guide = true
			for kind in Colony.ROOM_TYPES:
				check(label.text.contains(tr(kind+"_PLACEMENT")), "Field guide omitted placement for "+kind)
			check(not label.text.contains(tr("HOUSING_CURRENT") % [8,Colony.MAX_POPULATION]), "Static guide froze the starting housing capacity")
	check(found_guide,"Field guide lacks chamber placement advice")
	for large in [false,true]:
		scene.set_large_text(large)
		for viewport in [Vector2i(360,640),Vector2i(393,852),Vector2i(1280,800)]:
			root.size = viewport
			scene.open_build_catalog()
			await settle()
			for kind in scene.build_catalog_cards:
				var card: Button = scene.build_catalog_cards[kind]
				var cost := expected_cost(kind)
				var next_y := 0.0
				var shows_cost := false
				for child in card.get_children():
					if child is Label:
						shows_cost = shows_cost or child.text == cost
						check(child.position.y >= next_y, "Catalog rows overlap for "+kind)
						next_y = child.get_rect().end.y
						check(child.get_visible_line_count() == child.get_line_count(), "Catalog hides a purpose line for "+kind)
						check(child.get_rect().end.y <= card.size.y and child.get_rect().end.x <= card.size.x, "Catalog purpose escapes its card")
				check(shows_cost, "Catalog price or upkeep is missing for "+kind)
			scene._build_catalog_dialog.hide()
			for index in Colony.ROOM_TYPES.size():
				var kind: String = Colony.ROOM_TYPES[index]
				check(tr(kind+"_PLACEMENT") != kind+"_PLACEMENT", "Missing placement translation for "+kind)
				scene.selected_room = kind
				scene.open_build_info()
				await settle()
				check(scene._build_info_dialog.dialog_text.contains(tr(kind+"_HELP")), "Build details lack purpose for "+kind)
				check(scene._build_info_dialog.dialog_text.contains(tr("ROOM_PLACEMENT_TITLE")) and scene._build_info_dialog.dialog_text.contains(tr(kind+"_PLACEMENT")), "Build details lack placement for "+kind)
				check(scene._build_info_dialog.dialog_text.contains(expected_cost(kind)), "Build details lack price or upkeep for "+kind)
				check(scene._build_info_scroll.scroll_vertical == 0,"Reopening build details retained old scroll")
				await check_reader(scene._build_info_dialog,scene._build_info_scroll,scene._build_info_dialog.get_ok_button())
				scene._build_info_dialog.hide()
				scene.open_inspector("room",index)
				await settle()
				check(scene._inspector_dialog.dialog_text.contains(tr(kind+"_PLACEMENT")), "Existing chamber lost its placement advice")
				await check_reader(scene._inspector_dialog,scene._room_inspector_scroll,scene.assign_button)
				var reading_at: int = scene._room_inspector_scroll.scroll_vertical
				scene.refresh_inspector()
				await settle()
				check(scene._room_inspector_scroll.scroll_vertical == reading_at,"Live room refresh reset the reading position")
				scene._inspector_dialog.hide()
			scene.open_inspector("surface",0)
			await settle()
			check(scene._surface_policy_panel.visible and not scene._room_inspector_scroll.visible,"Room reader covered the surface policy controls")
			scene._inspector_dialog.hide()
			scene.open_inspector("queen",0)
			await settle()
			check(scene._inspector_dialog.get_label().visible and not scene._room_inspector_scroll.visible,"Room reader replaced the queen inspector")
			scene._inspector_dialog.hide()
	check(scene.colony.snapshot() == snapshot,"Reading chamber purposes changed the colony")
	scene.free()
	await process_frame
	if failures == 0:
		print("PASS: purpose and placement for all chambers, shared field guide, scrollable Standard/Large room readers across three viewports, reachable actions, retained scroll and unaffected inspectors/simulation")
	quit(0 if failures == 0 else 1)

func _initialize() -> void:
	run.call_deferred()
