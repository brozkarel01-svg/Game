extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func fixture():
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.colony.chamber_ready = true
	scene.colony.founding_elapsed = Colony.FOUNDING_DURATION
	scene.colony.founding_progress = 1.0
	scene.colony.elapsed = 90
	scene.colony.workers = 8
	scene.colony.sync_agents()
	for i in 3:
		scene.colony.plan_room(Colony.ROOM_TYPES[i], i)
		scene.colony.rooms[i].progress = 0.90 if i == 2 else 1.0
	scene.colony.agents[0].phase = "return"
	scene.colony.agents[0].slot = 1
	scene.colony.agents[0].travel = 0.35
	scene.colony.agents[0].cargo = 2.0
	scene.reset_visuals()
	scene.update_actor_motion(0)
	return scene

func run() -> void:
	for speed in [1, 4]:
		var scene = fixture()
		var previous: Dictionary = {}
		var maximum := 0.0
		var tracked_id: int = scene.colony.agents[0].id
		var tracked_distance := 0.0
		var nearest_store := INF
		# Keep the complete original simulated journey when the base pace slows.
		# Commands still occur at the same simulation ages, before and after the
		# returning carrier reaches storage; lowering travel assertions hides bugs.
		for frame in int(ceil(960.0 / Colony.BASE_TEMPO)):
			if frame == int(180 / Colony.BASE_TEMPO):
				scene.colony.gather_priority = false
			if frame == int(300 / Colony.BASE_TEMPO):
				scene.colony.gather_priority = true
			if frame == int(420 / Colony.BASE_TEMPO):
				scene.colony.request_removal(1)
			if frame == int(500 / Colony.BASE_TEMPO):
				# The remaining IDs must keep their own previous poses, even if
				# removing the first array item shifts every remaining index.
				scene.colony.agents.remove_at(0)
				scene.colony.workers -= 1
			if frame == int(600 / Colony.BASE_TEMPO):
				scene.colony.workers += 1
				scene.colony.sync_agents()
			scene.speed = speed
			scene._process(1.0 / 60)
			for id in scene.actor_motion.poses:
				var pose: Dictionary = scene.actor_motion.poses[id]
				if previous.has(id):
					var step: float = pose.position.distance_to(previous[id].position)
					maximum = maxf(maximum, step)
					if id == tracked_id:
						tracked_distance += step
					check(step <= AntMotion.SPEED * speed * Colony.BASE_TEMPO / 60 + 0.02, "Actor %d jumped %.2fpx at %dx frame%d" % [id, step, speed, frame])
				if id == tracked_id:
					nearest_store = minf(nearest_store, pose.position.distance_to(Vector2(240, 551)))
				if not pose.local:
					var branch: int = pose.branch
					var on_path := NestArt.point_along(scene.actor_motion.path(branch), pose.distance / maxf(scene.actor_motion.length(branch), 0.001))
					check(pose.position.distance_to(on_path) < 0.01, "Actor left its excavated passage")
				previous[id] = pose.duplicate(true)
			for id in previous.keys():
				if not scene.actor_motion.poses.has(id):
					previous.erase(id)
		check(tracked_distance > 120, "Tracked worker did not travel through its trip")
		check(nearest_store < 8, "Returning worker never reached its food store")
		var saved: Dictionary = scene.colony.snapshot()
		check(scene.colony.save_game("user://identity.json") == OK, "Could not save actor identity")
		var restored := Colony.new()
		check(restored.load_game("user://identity.json"), "Could not load v6 actor identity")
		check(restored.agents == saved.agents and restored.next_agent_id == saved.next_agent_id, "Stable worker IDs did not round-trip")
		var poses_before: Dictionary = scene.actor_motion.poses.duplicate(true)
		scene.paused = true
		scene._process(0.2)
		check(scene.actor_motion.poses == poses_before, "Paused actor presentation changed")
		print("Continuity %dx: largest frame movement %.3fpx" % [speed, maximum])
		scene.free()
	# Legacy saves obtain deterministic unique identities once on migration.
	var legacy := Colony.new()
	legacy.workers = 3
	legacy.sync_agents()
	var data: Dictionary = legacy.snapshot()
	data.version = 5
	data.erase("next_agent_id")
	for agent in data.agents:
		agent.erase("id")
	var file := FileAccess.open("user://legacy_ids.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()
	check(legacy.load_game("user://legacy_ids.json"), "Could not migrate v5 actors")
	check(legacy.agents[0].id == 1 and legacy.agents[2].id == 3 and legacy.next_agent_id == 4, "Migration did not create unique stable IDs")
	if failures == 0:
		print("PASS: bounded continuous trips, idle/deposit/reverse/job changes, pantry removal, stable IDs through casualty/birth, paused poses, v6 roundtrip and v5 migration")
	quit(0 if failures == 0 else 1)
