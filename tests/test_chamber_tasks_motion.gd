extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 15:
			push_error(message)

func fixture() -> Colony:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.founding_progress = 1.0
	colony.workers = 4
	colony.sync_agents()
	for specification in [["NURSERY_ROOM", 0], ["PANTRY_ROOM", 1], ["LIVING_ROOM", 2], ["PROCESSING_ROOM", 3], ["REFUSE_ROOM", 5]]:
		check(colony.plan_room(specification[0], specification[1]), "Could not prepare a chamber task destination")
		colony.rooms[-1].progress = 1.0
	return colony

func verify_tasks(multiplier: int) -> void:
	var colony := fixture()
	var worker: Dictionary = colony.agents[0]
	var motion := AntMotion.new()
	motion.update(colony, colony.agents, 0, 0)
	var delta: float = Colony.BASE_TEMPO * multiplier / 60.0
	var phases := ["nursing", "guarding", "tending_stock", "processing", "cleaning"]
	var slots := [colony.nursery_slot(), -1, colony.storage_slot(), colony.processing_slot(), colony.refuse_slot()]
	var expected := ["nursing", "guarding", "tending_stock", "processing", "cleaning"]
	var travelled := 0.0
	for index in phases.size():
		worker.phase = phases[index]
		worker.slot = slots[index]
		worker.task_delay = 2.0
		worker.cargo = 0.0
		var observed := false
		var approached := false
		for frame in int(ceil(30.0 / delta)):
			var before: Vector2 = motion.poses[int(worker.id)].position
			colony.elapsed += delta
			worker.task_delay = maxf(0, worker.task_delay - delta)
			motion.update(colony, colony.agents, colony.elapsed, delta)
			var pose: Dictionary = motion.poses[int(worker.id)]
			var step: float = pose.position.distance_to(before)
			travelled += step
			check(step <= AntMotion.SPEED * delta + 0.02, "Changing to %s teleported at %d×" % [worker.phase, multiplier])
			var goal := motion._goal(colony, worker, colony.elapsed)
			var at_site: bool = pose.branch == goal.branch and absf(pose.distance - goal.distance) <= 8
			if goal.local != null:
				at_site = at_site and pose.position.distance_to(goal.local) <= 8
			if not at_site:
				approached = true
				check(not pose[expected[index]], "Task %s became visible before arrival" % worker.phase)
			if worker.task_delay > 0:
				check(not pose[expected[index]], "Task %s ignored its physical delay" % worker.phase)
			if not pose.local:
				check(pose.position.distance_to(motion.point(int(pose.branch), pose.distance)) < 0.01, "Task worker left the excavated route")
			if pose[expected[index]]:
				observed = true
				if worker.phase == "guarding":
					check(pose.position.distance_to(colony.guard_position(worker, colony.elapsed)) <= 8.01, "Guard left its entrance patrol")
				break
		check(approached and observed, "Task %s never both approached and visibly worked" % worker.phase)
	check(travelled > 300, "Chamber roles never actually moved through the colony")
	var frozen := motion.poses.duplicate(true)
	motion.update(colony, colony.agents, colony.elapsed, 0)
	check(motion.poses == frozen, "Paused chamber tasks changed their presentation")

func verify_resting() -> void:
	var colony := fixture()
	colony.workers = 30
	colony.sync_agents()
	for agent in colony.agents:
		agent.phase = "idle"
		agent.slot = -1
	var motion := AntMotion.new()
	var physical := colony.snapshot()
	motion.update(colony, colony.agents, colony.elapsed, 0)
	var rooms: Dictionary = {}
	var y_rows: Dictionary = {}
	for pose in motion.poses.values():
		rooms[int(pose.branch)] = true
		y_rows[roundf(pose.position.y * 10)] = true
		var edge := NestArt.royal_outline() if pose.branch < 0 else NestArt.outline("LIVING_ROOM", MapLayout.room_center(int(pose.branch)))
		check(Geometry2D.is_point_in_polygon(pose.position, edge), "Resting ant was placed in solid soil")
	check(rooms.has(-1) and rooms.has(2), "Resting ants did not use their living chamber")
	check(y_rows.size() > 10, "Resting ants still form repeated straight rows")
	check(colony.snapshot() == physical, "Visual resting berths mutated the simulation")

func verify_idle_wandering(multiplier: int) -> void:
	var colony := fixture()
	colony.workers = 30
	colony.sync_agents()
	for agent in colony.agents:
		agent.phase = "idle"
		agent.slot = -1
	var motion := AntMotion.new()
	var replay := AntMotion.new()
	var reversed := colony.agents.duplicate()
	reversed.reverse()
	var physical := colony.snapshot()
	motion.update(colony, colony.agents, 0, 0)
	replay.update(colony, reversed, 0, 0)
	var travelled: Dictionary = {}
	var still_for: Dictionary = {}
	var longest_rest: Dictionary = {}
	var mixed_activity := false
	var delta: float = Colony.BASE_TEMPO * multiplier / 60.0
	for frame in int(ceil(18.0 / delta)):
		var previous := motion.poses.duplicate(true)
		var time := (frame + 1) * delta
		motion.update(colony, colony.agents, time, delta)
		if multiplier == 16:
			replay.update(colony, reversed, time, delta)
		var moving := 0
		var resting := 0
		for id in motion.poses:
			var pose: Dictionary = motion.poses[id]
			var step: float = pose.position.distance_to(previous[id].position)
			check(step <= 12.0 * delta + 0.02, "Idle wandering exceeded its calm pace at %d×" % multiplier)
			check(step <= 0.01 or pose.walking, "Idle worker slid without walking animation at %d×" % multiplier)
			travelled[id] = float(travelled.get(id, 0.0)) + step
			var stopped: bool = not pose.walking and not pose.turning and step < 0.0001
			still_for[id] = float(still_for.get(id, 0.0)) + delta if stopped else 0.0
			longest_rest[id] = maxf(float(longest_rest.get(id, 0.0)), still_for[id])
			moving += 1 if pose.walking else 0
			resting += 1 if still_for[id] >= 0.5 else 0
		mixed_activity = mixed_activity or (moving > 0 and resting > 0)
	for id in travelled:
		check(travelled[id] > 12.0, "Idle worker %d stayed at its berth at %d×" % [id, multiplier])
		check(longest_rest[id] >= 0.5, "Idle worker %d never paused at %d×" % [id, multiplier])
	check(mixed_activity, "Idle workers moved and rested in lockstep at %d×" % multiplier)
	if multiplier == 16:
		check(motion.poses == replay.poses, "Idle movement depended on agent ordering or random state")
	var frozen := motion.poses.duplicate(true)
	motion.update(colony, colony.agents, 1000, 0)
	check(motion.poses == frozen, "Paused idle workers changed their presentation")
	check(colony.snapshot() == physical, "Idle wandering mutated the simulation")

func inside_resting_floor(position: Vector2, edge: PackedVector2Array) -> bool:
	# Body clearance plus two pixels for the stepped rendered bank.
	for index in edge.size():
		var nearest := Geometry2D.get_closest_point_to_segment(position, edge[index], edge[(index + 1) % edge.size()])
		if position.distance_to(nearest) < 5.5:
			return false
	# Godot's ray test can reject an interior point aligned with a vertex.
	# With clearance already proven, this tiny offset cannot cross the boundary.
	return Geometry2D.is_point_in_polygon(position, edge) or Geometry2D.is_point_in_polygon(position + Vector2(0.01, 0.01), edge)

func verify_idle_chamber_bounds() -> void:
	for kind in ["ROYAL"] + Colony.ROOM_TYPES:
		var colony := Colony.new()
		colony.chamber_ready = true
		colony.workers = 28
		colony.sync_agents()
		var slot := -1
		if kind != "ROYAL":
			slot = 0
			check(colony.plan_room(kind, slot), "Could not prepare %s for idle motion" % kind)
			colony.rooms[-1].progress = 1.0
		for agent in colony.agents:
			agent.phase = "idle"
			agent.slot = slot
		var edge := NestArt.royal_outline() if slot < 0 else NestArt.outline(kind, colony.room_center(slot))
		var motion := AntMotion.new()
		motion.update(colony, colony.agents, 0, 0)
		var safe := true
		var delta := Colony.BASE_TEMPO * 16 / 60.0
		for frame in 240:
			for pose in motion.poses.values():
				safe = safe and inside_resting_floor(pose.position, edge) and inside_resting_floor(pose.render_position, edge)
			motion.update(colony, colony.agents, (frame + 1) * delta, delta)
		check(safe, "Idle worker body crossed the %s floor edge" % kind)

func verify_royal_idle_transition(multiplier: int) -> void:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.workers = 1
	colony.sync_agents()
	var worker: Dictionary = colony.agents[0]
	worker.phase = "idle"
	worker.slot = -1
	worker.cargo = 0.0
	var motion := AntMotion.new()
	motion.update(colony, colony.agents, 0, 0)
	var delta := Colony.BASE_TEMPO * multiplier / 60.0
	var time := 0.0
	for phase in ["nursing", "idle"]:
		worker.phase = phase
		worker.task_delay = 0.0
		var arrived := false
		for frame in int(ceil(18.0 / delta)):
			var before: Vector2 = motion.poses[int(worker.id)].position
			time += delta
			motion.update(colony, colony.agents, time, delta)
			var pose: Dictionary = motion.poses[int(worker.id)]
			check(pose.position.distance_to(before) <= AntMotion.SPEED * delta + 0.02, "Royal idle/%s transition jumped at %d×" % [phase, multiplier])
			var goal := motion._goal(colony, worker, time)
			if pose.position.distance_to(goal.local) <= 0.81 and (phase == "idle" or pose.nursing):
				arrived = true
				break
		check(arrived, "Royal worker got stuck changing from idle to %s or back at %d×" % [phase, multiplier])

func verify_emergence() -> void:
	var colony := fixture()
	var motion := AntMotion.new()
	motion.update(colony, colony.agents, 0, 0)
	var established := motion.poses.duplicate(true)
	colony.workers += 1
	colony.sync_agents()
	var newborn: Dictionary = colony.agents[-1]
	newborn.phase = "outbound"
	newborn.slot = colony.storage_slot()
	motion.update(colony, colony.agents, 0, 0)
	var pose: Dictionary = motion.poses[int(newborn.id)]
	var pupal_bed := MapLayout.room_center(colony.nursery_slot()) + Vector2(25, -5)
	check(pose.position.distance_to(pupal_bed) < 0.01, "New worker did not emerge from the nursery's pupal bed")
	for id in established:
		check(motion.poses[id] == established[id], "Worker emergence moved an established individual")
	var distance := 0.0
	for frame in 600:
		var before: Vector2 = pose.position
		motion.update(colony, colony.agents, frame / 60.0, 1.0 / 60.0)
		pose = motion.poses[int(newborn.id)]
		var step: float = pose.position.distance_to(before)
		check(step <= AntMotion.SPEED / 60 + 0.02, "Newly emerged worker jumped to its first task")
		distance += step
	check(distance > 100, "Newly emerged worker never walked to its first task")

func _initialize() -> void:
	for multiplier in [1, 16]:
		verify_tasks(multiplier)
		verify_idle_wandering(multiplier)
		verify_royal_idle_transition(multiplier)
	verify_resting()
	verify_idle_chamber_bounds()
	verify_emergence()
	if failures == 0:
		print("PASS: chamber tasks and royal role transitions, calm idle walks with independent pauses at 1×/16×, deterministic presentation, frozen pause and safe bodies in every chamber")
	quit(0 if failures == 0 else 1)
