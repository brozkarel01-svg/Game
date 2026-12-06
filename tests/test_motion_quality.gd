extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 15:
			push_error(message)

func fixture(count: int = 1) -> Colony:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.founding_progress = 1.0
	colony.elapsed = 70
	colony.workers = count
	colony.sync_agents()
	for spec in [["NURSERY_ROOM", 0], ["PANTRY_ROOM", 1], ["LIVING_ROOM", 2], ["PROCESSING_ROOM", 3], ["REFUSE_ROOM", 5]]:
		check(colony.plan_room(spec[0], spec[1]), "Could not prepare motion quality chambers")
		colony.rooms[-1].progress = 1.0
	return colony

func trace(fps: int) -> Dictionary:
	var c := fixture()
	var agent: Dictionary = c.agents[0]
	agent.slot = c.storage_slot()
	agent.phase = "outbound"
	agent.travel = 0.0
	var motion := AntMotion.new()
	motion.update(c, c.agents, c.elapsed, 0)
	var delta := 1.0 / fps
	var distance := 0.0
	var max_gap := 0.0
	var previous: Dictionary = motion.poses[int(agent.id)].duplicate(true)
	for frame in fps * 10:
		var time := (frame + 1.0) / fps
		agent.travel = minf(0.94, time * Colony.WALK_SPEED / c.worker_route_length(agent))
		motion.update(c, c.agents, c.elapsed + time, delta)
		var pose: Dictionary = motion.poses[int(agent.id)]
		var travelled: float = pose.position.distance_to(previous.position)
		distance += travelled
		check(travelled <= AntMotion.SPEED * delta + 0.02, "Navigation exceeded its movement budget at %d FPS" % fps)
		check(pose.render_position.distance_to(previous.render_position) <= AntMotion.SPEED * delta + 0.02, "Visible body jumped at %d FPS" % fps)
		check(absf(angle_difference(previous.angle, pose.angle)) <= AntMotion.TURN_SPEED * delta + 0.00001, "Body rotated twice in one frame at %d FPS" % fps)
		max_gap = maxf(max_gap, pose.render_position.distance_to(pose.position))
		previous = pose.duplicate(true)
	check(distance > 250, "Frame-rate test hid a frozen or stalled worker")
	check(max_gap <= 2.15, "Visible lane accumulated a gap on curved surface at %d FPS: %.3f" % [fps, max_gap])
	return {"position": previous.position, "render_position": previous.render_position, "angle": previous.angle, "distance": distance}

func verify_rates() -> void:
	var slow := trace(30)
	var normal := trace(60)
	var fast := trace(120)
	check(slow.position.distance_to(fast.position) < 2.5 and normal.position.distance_to(fast.position) < 1.5, "Walking distance materially depended on rendering frame rate")
	check(absf(angle_difference(normal.angle, fast.angle)) < 0.15, "Steering materially depended on rendering frame rate")

func verify_lanes_and_pickup() -> void:
	var c := fixture(20)
	var motion := AntMotion.new()
	for i in c.agents.size():
		var agent: Dictionary = c.agents[i]
		agent.slot = -1
		agent.phase = "outbound" if i < 10 else "return"
		agent.travel = 0.6
	motion.update(c, c.agents, c.elapsed, 0)
	for frame in 45:
		var time := (frame + 1) / 60.0
		for i in c.agents.size():
			var agent: Dictionary = c.agents[i]
			agent.travel = 0.6 + (1 if i < 10 else -1) * time * 42.0 / c.worker_route_length(agent)
		motion.update(c, c.agents, c.elapsed + time, 1.0 / 60)
	var outgoing := 0.0
	var returning := 0.0
	for i in c.agents.size():
		var pose: Dictionary = motion.poses[int(c.agents[i].id)]
		var tangent := (motion.point(int(pose.branch), pose.distance + 4) - motion.point(int(pose.branch), pose.distance - 4)).normalized()
		var lateral: float = (Vector2(pose.render_position) - Vector2(pose.position)).dot(tangent.orthogonal())
		check(absf(lateral) <= 1.75, "Passing worker left its narrow safe lane")
		if i < 10:
			outgoing += lateral / 10
		else:
			returning += lateral / 10
	check(outgoing > 1.2 and returning < -1.2, "Opposing streams still draw on exactly the same centre line")
	# Gathering workers spread within the finite seed patch rather than all
	# occupying its central pixel. No resources are changed by presentation.
	for agent in c.agents:
		agent.phase = "collect"
		agent.travel = 1.0
	motion.clear()
	motion.update(c, c.agents, c.elapsed, 0)
	var snapshot := c.snapshot()
	for frame in 180:
		motion.update(c, c.agents, c.elapsed + frame / 60.0, 1.0 / 60)
	var locations: Dictionary = {}
	for pose in motion.poses.values():
		locations[Vector2i(Vector2(pose.render_position).round())] = true
		check(pose.render_position.distance_to(Colony.SURFACE_FOOD) < 16, "Gathering berth left the food patch")
	check(locations.size() >= 16, "Twenty collectors still collapse into a single spot")
	check(c.snapshot() == snapshot, "Avoiding visual overlaps changed stored food or agent state")

func verify_settled_and_large_steps() -> void:
	var c := fixture()
	var agent: Dictionary = c.agents[0]
	agent.slot = c.nursery_slot()
	agent.phase = "nursing"
	agent.task_delay = 0.0
	var motion := AntMotion.new()
	motion.update(c, c.agents, c.elapsed, 0)
	var last: Dictionary = motion.poses[int(agent.id)].duplicate(true)
	var late_turn := 0.0
	var late_motion := 0.0
	var cared := false
	for frame in 1800:
		motion.update(c, c.agents, c.elapsed + frame / 60.0, 1.0 / 60)
		var pose: Dictionary = motion.poses[int(agent.id)]
		cared = cared or pose.nursing
		if frame >= 1200:
			late_turn += absf(angle_difference(last.angle, pose.angle))
			late_motion += pose.render_position.distance_to(last.render_position)
		last = pose.duplicate(true)
	check(cared and late_turn < 0.01 and late_motion < 0.01, "Settled nurse keeps shuffling or spinning between work and movement headings")
	var frozen := motion.poses.duplicate(true)
	motion.update(c, c.agents, c.elapsed, 0)
	check(motion.poses == frozen, "Pause changed render lanes, speed or turning state")
	# A sudden priority change and a slow frame must retain speed/turn budgets.
	agent.phase = "cleaning"
	agent.slot = c.refuse_slot()
	agent.task_delay = 0
	var walked := 0.0
	for frame in 45:
		var delta := 0.4 if frame % 4 == 0 else 1.0 / 30
		var before: Dictionary = motion.poses[int(agent.id)].duplicate(true)
		motion.update(c, c.agents, c.elapsed + frame * 0.1, delta)
		var pose: Dictionary = motion.poses[int(agent.id)]
		walked += pose.position.distance_to(before.position)
		check(pose.position.distance_to(before.position) <= AntMotion.SPEED * delta + 0.02, "Slow frame teleported a reassigned worker")
		check(pose.render_position.distance_to(before.render_position) <= AntMotion.SPEED * delta + 0.02, "Slow frame teleported its visible body")
		check(absf(angle_difference(before.angle, pose.angle)) <= AntMotion.TURN_SPEED * delta + 0.00001, "Slow frame exceeded the turn limit")
	check(walked > 100, "Worker did not leave its old work site after reassignment")

func verify_live_excavation(kind: String, removing: bool) -> void:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = 2
	c.food = 100
	c.gather_priority = false
	c.sync_agents()
	check(c.plan_room(kind, 0), "Could not prepare live excavation")
	var room: Dictionary = c.rooms[0]
	if removing:
		room.progress = 1.0
		check(c.request_removal(0), "Could not queue live backfilling")
	var old: Array[float] = [float(room.progress)]
	c.before_tick.connect(func(): old[0] = float(room.progress))
	var motion := AntMotion.new()
	motion.update(c, c.agents, c.elapsed, 0)
	var tracked := 0
	var in_contact := 0
	var max_gap := 0.0
	var walked := 0.0
	var delta := Colony.BASE_TEMPO / 30.0
	var observation_time := 35.0 if removing else 100.0
	for frame in int(ceil(observation_time / delta)):
		c.advance(delta)
		var job := c.active_job()
		if job.is_empty():
			break
		var progress := lerpf(old[0], float(room.progress), c.accumulator / Colony.STEP)
		var front := NestArt.excavation_front(MapLayout.room_center(0), progress, kind)
		if progress <= 0.45:
			front = NestArt.point_along(c.room_segment(0), progress / 0.45)
		var view := {"key": c.work_key(), "progress": progress, "front": front}
		var previous: Vector2 = motion.poses[1].position
		motion.update(c, c.agents, c.elapsed - Colony.STEP + c.accumulator, delta, view)
		var step: float = motion.poses[1].position.distance_to(previous)
		walked += step
		check(step <= AntMotion.SPEED * delta + 0.02, "Real excavation exceeded movement budget")
		if progress <= 0.55 or progress >= 0.95:
			continue
		var gap := INF
		var contact := false
		for worker in c.agents:
			if worker.phase != "digging" or worker.work_job != view.key or worker.work_delay > 0:
				continue
			var pose: Dictionary = motion.poses[worker.id]
			var goal := motion._goal(c, worker, c.elapsed - Colony.STEP + c.accumulator)
			gap = minf(gap, Vector2(pose.position).distance_to(goal.local))
			contact = contact or pose.working
		if is_finite(gap):
			tracked += 1
			max_gap = maxf(max_gap, gap)
			if contact:
				in_contact += 1
	var ratio := float(in_contact) / maxi(1, tracked)
	print("Excavation ", kind, " removing=", removing, " contact=", snappedf(ratio, 0.001), " max gap=", snappedf(max_gap, 0.01))
	check(tracked > 100 and walked > 100, "Real excavation test missed either its walk or its moving chamber face")
	check(ratio > 0.65, "Moving %s face left its staffed worker behind (%s %.0f%%)" % [kind, "backfill" if removing else "digging", ratio * 100])
	check(max_gap < 16, "Moving %s face outran worker by %.1fpx" % [kind, max_gap])

func _initialize() -> void:
	verify_rates()
	verify_lanes_and_pickup()
	verify_settled_and_large_steps()
	for kind in Colony.ROOM_TYPES:
		verify_live_excavation(kind, false)
		verify_live_excavation(kind, true)
	if failures == 0:
		print("PASS: frame-rate independent bounded steering, curved passing lanes, distributed collectors, settled work without spins, pause and slow-frame task changes")
	quit(0 if failures == 0 else 1)
