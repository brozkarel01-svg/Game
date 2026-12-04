extends SceneTree

var failures := 0
var scene: Control

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(480, 900)
	root.gui_embed_subwindows = true
	scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	var c: Colony = scene.colony
	c.advance(Colony.FOUNDING_DURATION)
	c.workers = 8
	c.sync_agents()
	for slot in 3:
		check(c.plan_room(Colony.ROOM_TYPES[slot], slot), "Could not create intelligence UI fixture")
		c.room_at(slot).progress = 1
	scene.select_tab("colony")
	c.food = 0.5
	c.elapsed = 60
	scene._process(0)
	check(scene.labels.status.text == tr("FOOD_WARNING"), "Critical food warning was hidden by the colony activity summary")
	scene.open_priorities()
	scene._process(0)
	check(scene._priorities_summary.text.contains(tr("BEHAVIOR_FOOD_URGENT")), "Live priorities summary does not explain low food reserves")
	check(not scene._priorities_summary.text.contains("BEHAVIOR_"), "An untranslated behavior key reached the priorities window")
	for i in 3:
		await process_frame
	check(scene._priorities_summary.get_rect().end.y + scene._priorities_summary.get_parent().position.y < scene._priorities_dialog.size.y - 44, "The extra behavior summary overlaps the dialog's Close button")
	scene._priorities_dialog.hide()
	# The ordinary colony shelters automatically; an explicit expedition remains an order.
	c.food = 30
	c.elapsed = Colony.DANGER_START + 2
	var carrier: Dictionary = c.agents[0]
	carrier.phase = "return"
	carrier.slot = 1
	carrier.travel = 0.8
	carrier.cargo = 2.0
	carrier.cargo_kind = "plant"
	scene._process(0)
	check(scene.labels.status.text == tr("SPIDER_SHELTER_WARNING"), "A predator warning does not describe the automatic safety response")
	scene.open_inspector("worker", int(carrier.id))
	check(scene._inspector_dialog.dialog_text.contains(tr("ASSIGNMENT_SHELTERING")), "Worker details do not explain safe retreat")
	check(scene._inspector_dialog.dialog_text.contains("2.0 plant food"), "The shelter explanation hid a loaded worker's cargo")
	scene._inspector_dialog.hide()
	c.elapsed = Colony.DANGER_START + Colony.DANGER_WARNING + 1
	scene._process(0)
	check(scene.labels.status.text == tr("SPIDER_SHELTERING"), "Active predator status still asks the player to recall already sheltering foragers")
	carrier.expedition = true
	scene.open_inspector("worker", int(carrier.id))
	check(scene._inspector_dialog.dialog_text.contains("Following your expedition order."), "An explicit expedition was described as autonomous sheltering")
	scene._inspector_dialog.hide()
	carrier.expedition = false
	c.expedition_size = 0
	c.elapsed = 70
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)
	for agent in c.agents:
		agent.phase = "idle"
		agent.cargo = 0.0
		agent.travel = 0.0
		agent.slot = -1
	scene._process(0)
	check(scene.labels.status.text == tr("BEHAVIOR_RESTING"), "All-Off did not show a useful resting explanation")
	check(c.work_priority("foraging") == 0, "Displaying urgent behavior overrode an explicit Off setting")
	# Interpolation must follow stable IDs rather than old array positions.
	for i in c.agents.size():
		c.agents[i].phase = "outbound"
		c.agents[i].slot = 1
		c.agents[i].travel = 0.1 + i * 0.02
	scene.capture_previous()
	var target_id := int(c.agents[5].id)
	var old_fraction := float(c.agents[5].travel)
	c.agents[5].travel = old_fraction + 0.2
	c.agents.pop_front()
	c.workers -= 1
	c.agents.reverse()
	c.accumulator = Colony.STEP * 0.5
	var target_index := -1
	for i in c.agents.size():
		if int(c.agents[i].id) == target_id:
			target_index = i
	check(target_index >= 0, "ID cache fixture lost its tracked worker")
	if target_index >= 0:
		var view: Dictionary = scene.visual_agent(target_index)
		check(is_equal_approx(float(view.travel), old_fraction + 0.1), "Array reorder/death applied a different worker's interpolation history")
		check(int(view.id) == target_id, "ID cache replaced a surviving worker's identity")
	scene.reset_visuals()
	check(scene.previous_agents_by_id.is_empty(), "Load/reset kept a prior timeline's indexed history")
	if target_index >= 0:
		check(scene.visual_agent(target_index).travel == c.agents[target_index].travel, "Reset still blended an old worker position")
	if failures == 0:
		print("PASS: visible safety and food explanations, explicit expedition reasons, readable live priorities, authoritative Off, stable-ID interpolation after reorder/death and timeline reset")
	scene.free()
	quit(0 if failures == 0 else 1)
