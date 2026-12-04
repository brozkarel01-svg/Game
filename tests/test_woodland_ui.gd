extends SceneTree

# Integration coverage uses real viewport pointer/touch input. Audio assertions
# observe Godot's Dummy driver; hearing Safari output needs a physical iPhone.
var scene: Control
var failures := 0
var physical_window_input := false

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func click(point: Vector2) -> void:
	if physical_window_input:
		point = root.get_final_transform() * point
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, not physical_window_input)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, not physical_window_input)
	await process_frame

func tap(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.index = 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame

func modal_point(control: Control, dialog: Window) -> Vector2:
	return control.get_global_rect().get_center() + Vector2(dialog.position)

func button_with_text(node: Node, value: String) -> Button:
	if node is Button and node.text == value:
		return node
	for child in node.get_children():
		var found := button_with_text(child, value)
		if found != null:
			return found
	return null

func make_scene() -> Control:
	var instance: Control = load("res://scenes/main.tscn").instantiate()
	instance.restore_on_start = false
	root.add_child(instance)
	instance.set_process(false)
	instance.paused = true
	return instance

func choose_caste(kind: String) -> void:
	await click(scene.brood_button.get_global_rect().get_center())
	check(scene._brood_dialog.visible, "Brood chooser did not open from its actual button")
	scene._brood_scroll.ensure_control_visible(scene.caste_buttons[kind])
	await process_frame
	await process_frame
	await click(modal_point(scene.caste_buttons[kind], scene._brood_dialog))
	check(scene.colony.selected_brood_caste == kind, "Actual brood card did not select " + kind)
	check(not scene._brood_dialog.visible, "Brood choice did not close its dialog")

func run() -> void:
	root.size = Vector2i(480, 900)
	root.gui_embed_subwindows = true
	# The suite runs in its own XDG directory, never in the player's save space.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ColonyMusic.PREFS_PATH))
	scene = make_scene()
	await process_frame
	check(not scene.music.enabled and not scene.music.player.playing, "Fresh colony music autoplays")
	check(is_equal_approx(scene.music.volume_linear, 0.25), "Fresh music volume is not quiet by default")
	check(scene.settings_button.size.x >= 44 and scene.settings_button.size.y >= 44, "Settings touch target is too small")
	var c: Colony = scene.colony
	c.advance(Colony.FOUNDING_DURATION)
	c.brood.clear()
	c.food = 100
	scene.select_tab("colony")
	scene._process(0)
	await click(scene.brood_button.get_global_rect().get_center())
	check(scene._brood_dialog.visible and not scene.map_input_allowed(), "Brood chooser does not reserve map input")
	check(not scene.caste_buttons.worker.disabled, "Worker was locked before specialist rooms")
	for kind in Colony.CASTES.slice(1):
		check(scene.caste_buttons[kind].disabled, "Specialist unlocked without a completed rearing room: " + kind)
		scene._brood_scroll.ensure_control_visible(scene.caste_buttons[kind])
		await process_frame
		await process_frame
		await click(modal_point(scene.caste_buttons[kind], scene._brood_dialog))
		check(c.selected_brood_caste == "worker" and scene._brood_dialog.visible, "Locked specialist card accepted input")
	var count := c.rooms.size()
	scene.selected_room = "PANTRY_ROOM"
	await tap(Vector2(110, 550))
	check(c.rooms.size() == count and scene.world_view._touches.is_empty(), "Brood dialog leaked native touches to the map")
	scene._brood_dialog.hide()
	check(c.plan_room("REARING_ROOM", 0) and c.plan_room("GUARD_ROOM", 1), "New room fixture could not be planned")
	# Planned rooms do not prematurely unlock specialist eggs.
	check(not c.can_raise_caste("nurse"), "An unfinished rearing room unlocked specialist brood")
	c.room_at(0).progress = 1
	c.room_at(1).progress = 1
	scene._process(0)
	await click(scene.brood_button.get_global_rect().get_center())
	check(not scene.caste_buttons.nurse.disabled and not scene.caste_buttons.soldier.disabled, "Finished rearing room did not unlock both specialist cards")
	scene._brood_dialog.hide()
	# Each pointer-selected caste passes through all three real lifecycle stages.
	for kind in Colony.CASTES:
		await choose_caste(kind)
		var adults_before := c.workers
		var food_before := c.food
		c.brood.clear()
		c.lay_clock = 9
		c.advance(Colony.STEP)
		check(c.brood.size() == 1 and c.brood[0].caste == kind and c.brood[0].stage == 0, "Queen ignored selected egg caste: " + kind)
		check(food_before - c.food >= c.brood_caste_cost(kind), "Selected egg did not consume its caste's food cost")
		for stage in 3:
			if c.brood.is_empty():
				break
			c.brood[0].age = c.brood_stage_duration(c.brood[0]) - 0.0001
			c.advance(Colony.STEP)
			if stage < 2:
				check(c.brood.size() == 1 and c.brood[0].stage == stage + 1 and c.brood[0].caste == kind, "Development changed the selected caste")
		check(c.workers == adults_before + 1 and c.agents[-1].caste == kind, "Adult birth lost selected caste: " + kind)
	check(c.caste_counts() == {"worker": 1, "nurse": 1, "soldier": 1, "digger": 1, "carrier": 1, "miner": 1}, "Mixed caste HUD count does not match the six births")
	scene._process(0)
	await click(scene.settings_button.get_global_rect().get_center())
	check(scene._settings_dialog.visible and not scene.map_input_allowed(), "Settings button did not open a modal dialog")
	var snapshot := c.snapshot()
	await tap(Vector2(10, 400))
	check(c.snapshot() == snapshot and scene.world_view._touches.is_empty(), "Settings dialog leaked native touch to the colony")
	await click(modal_point(scene.music_button, scene._settings_dialog))
	await create_timer(0.48).timeout
	check(scene.music.enabled and scene.music.is_active(), "Actual music switch did not activate opted-in playback")
	var slider: HSlider = scene.volume_slider
	var slider_point := slider.get_global_rect().position + Vector2(slider.size.x * 0.65, slider.size.y * 0.5) + Vector2(scene._settings_dialog.position)
	await click(slider_point)
	check(scene.music.volume_linear >= 0.5 and scene.music.volume_linear <= 0.8 and is_equal_approx(scene.music.volume_linear, slider.value), "Actual volume slider does not control the music preference")
	var saved_volume: float = scene.music.volume_linear
	var save_button := button_with_text(scene._settings_dialog, tr("SAVE"))
	check(save_button != null, "Settings does not expose Save")
	if save_button != null:
		await click(modal_point(save_button, scene._settings_dialog))
	var restored := Colony.new()
	check(restored.load_game() and restored.selected_brood_caste == Colony.CASTES[-1] and restored.caste_counts() == c.caste_counts(), "Settings save did not preserve chosen caste and mixed adults")
	scene._settings_dialog.hide()
	# Player pause leaves background ambience running; app suspension pauses it.
	check(scene.paused and scene.music.is_active(), "Planning pause unexpectedly silenced the music")
	scene.enter_background()
	await create_timer(0.48).timeout
	check(scene.music.suspended and scene.music.player.stream_paused and not scene.music.is_active(), "App background left the loop playing")
	scene.leave_background()
	await create_timer(0.48).timeout
	check(not scene.music.suspended and scene.music.is_active(), "Returning to the app failed to resume activated music")
	scene.free()
	await create_timer(0.12).timeout
	# Reopen at actual iPhone window dimensions; later pointer events use its
	# final window transform instead of bypassing the scaling hit-test route.
	root.size = Vector2i(393, 852)
	physical_window_input = true
	# An enabled stored preference must still wait for a fresh real gesture.
	scene = make_scene()
	await process_frame
	check(scene.music.enabled and is_equal_approx(scene.music.volume_linear, saved_volume), "Music preference or volume did not survive reopening")
	check(not scene.music.player.playing and not scene.music.is_active(), "Stored enabled preference bypassed first-gesture autoplay rules")
	await tap(Vector2(240, 350))
	await create_timer(0.48).timeout
	check(scene.music.is_active(), "First real map touch did not unlock previously enabled audio")
	if scene._inspector_dialog.visible:
		scene._inspector_dialog.hide()
	await click(scene.settings_button.get_global_rect().get_center())
	await click(modal_point(scene.music_button, scene._settings_dialog))
	await create_timer(0.48).timeout
	check(not scene.music.enabled and scene.music.player.stream_paused, "Actual Off switch did not pause the loop")
	scene.free()
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS: actual mobile Settings/Brood cards, specialist locks, all selected caste births, mixed counts/save, modal native touch safety, music opt-in/volume/persistence and app suspension")
	quit(0 if failures == 0 else 1)

func _initialize() -> void:
	call_deferred("run")
