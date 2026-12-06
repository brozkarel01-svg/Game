extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)

func verify_model_arrival(speed: int, connection: bool) -> void:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_progress = 1.0
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.food = 30.0
	colony.gather_priority = false
	colony.workers = 1
	colony.sync_agents()
	if connection:
		check(colony.plan_room("NURSERY_ROOM", 0), "Could not create first corridor endpoint")
		colony.rooms[-1].progress = 1.0
		check(colony.plan_room("PANTRY_ROOM", 1), "Could not create second corridor endpoint")
		colony.rooms[-1].progress = 1.0
		check(colony.plan_connection(0, 1), "Could not plan the short side corridor")
	else:
		check(colony.plan_room("NURSERY_ROOM", 0), "Could not plan fresh excavation")
	var motion := AntMotion.new()
	motion.update(colony, colony.agents, 0, 0)
	var delta: float = Colony.BASE_TEMPO * speed / 60.0
	var saw_approach := false
	var saw_work := false
	var previous_progress := 0.0
	for frame in int(ceil(35.0 / delta)):
		colony.advance(delta)
		motion.update(colony, colony.agents, colony.elapsed + colony.accumulator, delta)
		var job := colony.active_job()
		if job.is_empty():
			break
		var progress := float(job.progress)
		var worker: Dictionary = colony.agents[0]
		var pose: Dictionary = motion.poses[int(worker.id)]
		if worker.phase == "digging" and float(worker.work_delay) > 0:
			saw_approach = true
			check(is_equal_approx(progress, previous_progress), "Construction advanced while its only worker was still approaching")
		if progress > previous_progress and not saw_work:
			saw_work = true
			check(pose.working and int(pose.work_key) == colony.work_key(), "Construction advanced before its worker visibly arrived at %dx" % speed)
		previous_progress = progress
	check(saw_approach and saw_work, "Test missed either the approach or the physical excavation phase")

func verify_topology_replacement() -> void:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_progress = 1.0
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.workers = 1
	colony.sync_agents()
	for specification in [["NURSERY_ROOM", 0, -1], ["LIVING_ROOM", 3, 0], ["PANTRY_ROOM", 4, 3], ["NURSERY_ROOM", 1, -1]]:
		check(colony.plan_room(specification[0], specification[1], specification[2]), "Could not build the detour for graph-motion test")
		colony.rooms[-1].progress = 1.0
	var worker: Dictionary = colony.agents[0]
	worker.slot = 4
	worker.phase = "outbound"
	worker.travel = 0.2
	var motion := AntMotion.new()
	motion.update(colony, colony.agents, 0, 0)
	var old_position: Vector2 = motion.poses[int(worker.id)].position
	var old_length := motion.length(4)
	check(colony.plan_connection(1, 4), "Could not add the useful shortcut")
	colony.connections[-1].progress = 1.0
	motion.update(colony, colony.agents, 0, 0)
	check(motion.length(4) < old_length - 30, "New side passage did not shorten the route")
	var pose: Dictionary = motion.poses[int(worker.id)]
	check(pose.position == old_position, "Completing a shortcut teleported a worker on its old path")
	check(int(pose.branch) >= 10000, "Old in-transit path was discarded before its worker could leave")
	for frame in 1800:
		var before: Vector2 = pose.position
		motion.update(colony, colony.agents, frame / 60.0, 1.0 / 60.0)
		pose = motion.poses[int(worker.id)]
		check(pose.position.distance_to(before) <= AntMotion.SPEED / 60.0 + 0.02, "Route replacement caused a later worker jump")
	check(int(pose.branch) == 4, "Worker never joined the newly available route")
	# A worker parked in the room need not take a trip just because a new
	# route to the same room was discovered.
	worker.phase = "idle"
	motion.clear()
	motion.update(colony, colony.agents, 0, 0)
	var parked: Dictionary = motion.poses[int(worker.id)]
	var parked_position: Vector2 = parked.position
	colony.connections.clear()
	motion.update(colony, colony.agents, 0, 0)
	check(parked.position == parked_position and int(parked.branch) == 4, "A parked worker left its chamber after a route change")

func _initialize() -> void:
	for speed in [1, 16]:
		var colony := Colony.new()
		colony.chamber_ready = true
		colony.founding_progress = 1.0
		colony.founding_elapsed = Colony.FOUNDING_DURATION
		colony.workers = 1
		colony.sync_agents()
		check(colony.plan_room("NURSERY_ROOM", 0), "Could not plan test excavation")
		colony.rooms[0].progress = 0.9
		var worker: Dictionary = colony.agents[0]
		var motion := AntMotion.new()
		motion.update(colony, colony.agents, 0, 0)
		worker.phase = "digging"
		var delta: float = Colony.BASE_TEMPO * speed / 60.0
		var time := 0.0
		var working_seen := false
		var crossed_room_before_work := false
		for frame in int(ceil(15.0 / delta)):
			var before: Vector2 = motion.poses[int(worker.id)].position
			time += delta
			motion.update(colony, colony.agents, time, delta)
			var pose: Dictionary = motion.poses[int(worker.id)]
			var goal: Dictionary = motion._goal(colony, worker, time)
			check(pose.position.distance_to(before) <= AntMotion.SPEED * delta + 0.02, "Digger jumped to the excavation face at %dx" % speed)
			if goal.local != null and pose.position.distance_to(goal.local) > 8.01:
				check(not pose.working, "Digger worked before physically reaching its excavation face at %dx" % speed)
				if pose.branch == goal.branch and absf(pose.distance - goal.distance) < 0.01:
					crossed_room_before_work = true
			working_seen = working_seen or pose.working
		check(crossed_room_before_work, "Test never exercised the walk from chamber centre to excavation face")
		check(working_seen, "Digger never reached its work site at %dx" % speed)
	for speed in [1, 16]:
		verify_model_arrival(speed, false)
		verify_model_arrival(speed, true)
	verify_topology_replacement()
	if failures == 0:
		print("PASS: visible arrival before room/corridor excavation, 1x/16x continuity, safe route replacement")
	quit(0 if failures == 0 else 1)
