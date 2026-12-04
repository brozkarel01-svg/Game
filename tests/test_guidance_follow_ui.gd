extends SceneTree

var failures := 0
var scene: Control

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func settle_layout() -> void:
	for frame in 4:
		await process_frame

func stop_follow_by_touch(context: String) -> void:
	await settle_layout()
	var point: Vector2 = scene.follow_stop_button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = point
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		check(scene.world_view._touches.is_empty(), context + ": Stop touch also started a map gesture")
		check(scene.placement_preview.is_empty(), context + ": Stop touch created a placement draft")
	check(scene.world_view.followed_ant_id == -1 and not scene.follow_panel.visible, context + ": native Stop touch did not release tracking")
	check(not scene._inspector_dialog.visible, context + ": native Stop touch opened the underlying map inspector")
	scene._inspector_dialog.hide()

func check_follow_text_layout(agent: Dictionary) -> void:
	var original_phase: String = agent.phase
	agent.phase = "idle"
	scene.set_large_text(false)
	scene.refresh_follow_controls()
	await settle_layout()
	var compact_height: float = scene.follow_panel.size.y
	scene.set_large_text(true)
	var translations := FileAccess.open("res://localization/strings.csv", FileAccess.READ)
	var largest_height := 0.0
	var checked_haul_wait := false
	while not translations.eof_reached():
		var key: String = translations.get_csv_line()[0]
		if not key.begins_with("TASK_"):
			continue
		agent.phase = key.trim_prefix("TASK_").to_lower()
		scene.refresh_follow_controls()
		await settle_layout()
		check(scene.follow_label.get_rect().end.y <= scene.follow_panel.size.y, key + ": Large activity text extends below the tracking panel")
		check(scene.follow_label.get_rect().end.x <= scene.follow_stop_button.position.x, key + ": Large activity text overlaps Stop")
		check(scene.follow_stop_button.get_rect().end.y <= scene.follow_panel.size.y, key + ": Stop extends below the tracking panel")
		largest_height = maxf(largest_height, scene.follow_panel.size.y)
		checked_haul_wait = checked_haul_wait or key == "TASK_HAUL_WAIT"
	check(checked_haul_wait, "Large activity layout did not exercise the long hauling-wait label")
	agent.phase = "idle"
	scene.refresh_follow_controls()
	await settle_layout()
	check(scene.follow_panel.size.y < largest_height, "Tracking panel did not shrink when the activity became shorter")
	scene.set_large_text(false)
	await settle_layout()
	check(is_equal_approx(scene.follow_panel.size.y, compact_height), "Tracking panel did not return to its Standard text height")
	agent.phase = original_phase
	scene.refresh_follow_controls()

func run() -> void:
	root.size = Vector2i(480, 900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	scene.open_quests()
	check(scene._quest_reason.text == tr("GUIDANCE_PAUSED"), "What next did not explain the pause")
	check(scene._quest_action.text == tr("RESUME"), "Pause did not offer an actionable Resume")
	scene.open_guidance_action()
	check(not scene.paused and not scene.colony.saved_paused, "Guidance Resume did not persist the new pause state")
	check(scene._quest_reason.text == tr("GUIDANCE_FOUNDING"), "Guidance did not refresh after resuming")
	scene._quest_dialog.hide()
	var c: Colony = scene.colony
	c.advance(Colony.FOUNDING_DURATION)
	c.workers = 3
	c.sync_agents()
	while c.quest_status().completed and not c.quest_status().all_claimed:
		c.claim_quest()
	c.food = 0.5
	for site in c.surface_sites:
		c.set_surface_priority(int(site.id), 0)
	scene.open_quests()
	check(scene._quest_reason.text == tr("GUIDANCE_ALL_REST"), "Guidance did not explain resting food sources")
	scene.open_guidance_action()
	check(not scene._quest_dialog.visible and scene._inspector_dialog.visible and scene.inspector_kind == "surface", "Source guidance did not open the actual source controls")
	check(not c.surface_site_at(scene.inspector_id).is_empty(), "Source guidance selected a nonexistent source")
	scene._inspector_dialog.hide()
	var id := int(c.agents[0].id)
	scene.update_actor_motion(0)
	scene.open_inspector("worker", id)
	check(scene.follow_button.visible, "Ant inspector did not offer Follow ant")
	var before := c.snapshot(false)
	scene.follow_inspected_ant()
	check(scene.world_view.followed_ant_id == id and scene.follow_panel.visible, "Follow action did not start a visible tracking state")
	check(not scene._inspector_dialog.visible, "Following kept the ant hidden behind its inspector")
	check(scene.follow_label.text.contains("#" + str(id)) and not scene.follow_label.text.contains("TASK_"), "Tracking label did not identify the ant and its current activity")
	check(c.snapshot(false) == before, "Following changed the colony")
	await check_follow_text_layout(c.agents[0])
	await stop_follow_by_touch("Inspection mode")
	scene.choose_room(Colony.ROOM_TYPES.find("PANTRY_ROOM") + 1, false)
	scene.open_inspector("worker", id)
	scene.follow_inspected_ant()
	await stop_follow_by_touch("Build mode")
	scene.choose_room(0, false)
	scene.open_inspector("worker", id)
	scene.follow_inspected_ant()
	check(scene.save_current() == OK, "Could not save the same-instance load fixture")
	scene.restore_colony(true)
	check(scene.world_view.followed_ant_id == -1, "Loading into the same colony object retained an old followed identity")
	scene.refresh_follow_controls()
	check(not scene.follow_panel.visible, "Loading left a stale tracking panel")
	if failures == 0:
		print("PASS: actionable guidance, source controls, ant tracking, every Large activity label, native Stop touch isolation and same-instance load cleanup")
	scene.free()
	quit(0 if failures == 0 else 1)
