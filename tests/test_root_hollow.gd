extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func seed_cache(colony: Colony) -> Dictionary:
	return colony.resource_at(Colony.ROOT_SEED_CACHE_ID)

func round_trip(colony: Colony) -> Colony:
	var result := ColonyBackup.decode(ColonyBackup.encode(colony, true, 0.0))
	check(result.ok, "Root hollow save could not be restored")
	return result.get("candidate")

func migrated_colony() -> Colony:
	var original := Colony.new()
	original.chamber_ready = true
	original.founding_elapsed = Colony.FOUNDING_DURATION
	original.founding_progress = 1.0
	original.food = 12.0
	original.workers = original.population_capacity()
	original.sync_agents()
	for role in Colony.WORK_ROLES:
		original.set_work_priority(role, 0)
	for site in original.surface_sites:
		original.set_surface_priority(int(site.id), 0)
	var old_save := original.snapshot(false)
	old_save.version = 19
	old_save.resource_patches = old_save.resource_patches.filter(func(patch): return int(patch.id) != Colony.ROOT_SEED_CACHE_ID)
	var path := "user://root_hollow_v19.json"
	var restored := Colony.new()
	var saved := Colony.write_snapshot_file(path, JSON.stringify(old_save))
	var loaded := saved == OK and restored.load_game(path)
	DirAccess.remove_absolute(path)
	check(loaded, "Version 19 colony with no seed cache failed to migrate")
	if not loaded:
		return null
	var patch := seed_cache(restored)
	check(not patch.is_empty() and not patch.get("discovered", true) and patch.get("remaining") == Colony.ROOT_SEED_AMOUNT,
		"Migration did not add the hidden, full seed cache")
	check(restored.rooms.is_empty() and restored.delivered == original.delivered, "Migration excavated or delivered the cache for the player")
	return restored

func check_excavation_and_hauling(colony: Colony) -> void:
	var fungus := colony.fungus
	var hollow := colony.plan_room_at(Colony.ROOT_HOLLOW, Colony.ROOT_HOLLOW_CENTER)
	check(hollow >= 0 and colony.fungus == fungus, "The root hollow could not be planned for free")
	if hollow < 0:
		return
	colony.set_work_priority("digging", 1)
	var patch := seed_cache(colony)
	var saw_hidden_work := false
	for tick in 480:
		colony.advance(Colony.STEP)
		var progress := float(colony.room_at(hollow).progress)
		if progress > 0.0 and progress < 1.0 and not patch.discovered:
			saw_hidden_work = true
		if patch.discovered:
			break
	check(saw_hidden_work, "The seed cache did not stay hidden during excavation")
	check(patch.discovered and patch.remaining == Colony.ROOT_SEED_AMOUNT, "Excavating did not reveal the untouched finite seed cache")
	if not patch.discovered:
		return
	check(colony.storage_slot() == -1 and colony.first_room_slot("MINE_ROOM") == -1, "The royal storage fixture unexpectedly uses a pantry or mine")
	colony.set_work_priority("digging", 0)
	colony.set_work_priority("foraging", 1)
	var surface_before := colony.surface_food
	var motion := AntMotion.new()
	var saw_pickup := false
	var saw_visible_return := false
	var visible_before_pickup := false
	var every_delivery_reached_storage := true
	var delta := Colony.STEP / 8.0
	for frame in 3840:
		var delivered_before := colony.delivered
		colony.advance(delta)
		if colony.delivered > delivered_before:
			var reached_storage := false
			for agent in colony.agents:
				var last_pose: Dictionary = motion.poses.get(int(agent.id), {})
				if not last_pose.is_empty() and last_pose.cargo and last_pose.get("cargo_style") == "seed" and agent.cargo == 0.0:
					reached_storage = reached_storage or Vector2(last_pose.position).distance_to(colony.storage_position(-1)) < 22.0
			every_delivery_reached_storage = every_delivery_reached_storage and reached_storage
		motion.update(colony, colony.agents, colony.elapsed, delta)
		for agent in colony.agents:
			var pose: Dictionary = motion.poses[int(agent.id)]
			var visible_seed: bool = pose.cargo and pose.get("cargo_style") == "seed" and pose.cargo_kind == "plant"
			if patch.remaining == Colony.ROOT_SEED_AMOUNT and visible_seed:
				visible_before_pickup = true
			if not saw_pickup and int(agent.resource_id) == Colony.ROOT_SEED_CACHE_ID and agent.cargo > 0.0:
				saw_pickup = true
				check(patch.remaining < Colony.ROOT_SEED_AMOUNT and colony.delivered == 0.0 and colony.plant_food.is_empty(),
					"Picking up the seeds did not debit the cache before crediting storage")
				var restored := round_trip(colony)
				if restored != null:
					var carriers := restored.agents.filter(func(item): return item.id == agent.id)
					check(carriers.size() == 1 and carriers[0].cargo == agent.cargo and carriers[0].resource_id == agent.resource_id
						and carriers[0].phase == agent.phase and seed_cache(restored).remaining == patch.remaining,
						"Reload changed a seed load in transit")
			if agent.phase == "mining_return" and int(agent.resource_id) == Colony.ROOT_SEED_CACHE_ID and visible_seed:
				saw_visible_return = true
		if is_equal_approx(colony.delivered, Colony.ROOT_SEED_AMOUNT):
			break
	check(saw_pickup and saw_visible_return and not visible_before_pickup, "The picked-up seeds did not visibly travel back on a worker")
	check(every_delivery_reached_storage and colony.plant_food.get("seed", 0.0) > 0.0, "Workers did not deliver seeds into typed royal storage")
	check(is_equal_approx(colony.delivered, Colony.ROOT_SEED_AMOUNT) and patch.remaining == 0.0 and colony.surface_food == surface_before,
		"Harvesting the entire cache lost seeds, duplicated seeds, or consumed a surface source")
	var restored := round_trip(colony)
	if restored == null:
		return
	for tick in 400:
		restored.advance(Colony.STEP)
	check(seed_cache(restored).remaining == 0.0 and is_equal_approx(restored.delivered, Colony.ROOT_SEED_AMOUNT),
		"A spent hollow regenerated or paid out more seeds after reload")

func check_full_pantry() -> void:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.founding_progress = 1.0
	colony.elapsed = Colony.DANGER_START + 1.0
	colony.workers = 1
	colony.sync_agents()
	assert(colony.plan_room("PANTRY_ROOM", 0))
	colony.room_at(0).progress = 1.0
	var hollow := colony.plan_room_at(Colony.ROOT_HOLLOW, Colony.ROOT_HOLLOW_CENTER)
	assert(hollow >= 0)
	colony.room_at(hollow).progress = 1.0
	colony.set_assignment_mode(true)
	assert(colony.assign_agent_to_room(int(colony.agents[0].id), 0))
	var carrier: Dictionary = colony.agents[0]
	for i in 200:
		colony.tick_workers()
		if carrier.phase == "mining_return":
			break
	check(carrier.resource_id == Colony.ROOT_SEED_CACHE_ID and carrier.cargo > 0.0 and carrier.slot == 0,
		"A pantry forager did not gather underground seeds during the spider warning")
	var amount := float(carrier.cargo)
	colony.food = colony.food_capacity()
	for i in 200:
		colony.tick_workers()
		if carrier.travel == 0.0:
			break
	check(carrier.travel == 0.0 and carrier.cargo == amount and colony.delivered == 0.0,
		"Arriving at a full pantry lost or duplicated the seed load")
	colony.food -= amount
	colony.tick_workers()
	check(carrier.cargo == 0.0 and colony.delivered == amount and colony.plant_food.get("seed") == amount,
		"Making room in the pantry did not accept the saved seed load")

func click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame

func check_map_confirmation() -> void:
	root.size = Vector2i(480, 900)
	var scene: Control = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.paused = true
	scene.colony.advance(Colony.FOUNDING_DURATION)
	scene.world_view.fit_world()
	scene.select_tab("build")
	await process_frame
	var point: Vector2 = scene.world_view.world_to_view(Colony.ROOT_HOLLOW_CENTER) + Vector2(0, 196)
	var fungus: int = scene.colony.fungus
	await click(point)
	check(scene.colony.rooms.is_empty() and scene.placement_preview.get("valid", false) and scene.confirm_placement_button.visible,
		"Clicking the crack did not open a valid uncommitted construction preview")
	await click(scene.confirm_placement_button.get_global_rect().get_center())
	check(scene.colony.rooms.size() == 1 and scene.colony.rooms[0].kind == Colony.ROOT_HOLLOW
		and scene.placement_preview.is_empty() and scene.colony.fungus == fungus, "Confirming the draft did not schedule exactly one free hollow")
	scene.free()

func run() -> void:
	var colony := migrated_colony()
	if colony != null and not seed_cache(colony).is_empty():
		check_excavation_and_hauling(colony)
	check_full_pantry()
	await check_map_confirmation()
	if failures == 0:
		print("PASS: optional root hollow excavation, visible seed loads, storage and migration")
	quit(failures)

func _initialize() -> void:
	call_deferred("run")
