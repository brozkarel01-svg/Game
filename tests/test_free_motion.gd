extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)

func fixture(count: int = 1) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.founding_progress = 1
	c.workers = count
	c.food = 100
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)
	return c

func chamber(c: Colony, kind: String, point: Vector2) -> int:
	var slot := c.plan_room_at(kind, point)
	check(slot >= 12, "Free motion fixture could not place " + kind + ": " + c.placement_error(kind, point))
	if slot >= 0:
		c.room_at(slot).progress = 1
	return slot

func bounded(motion: AntMotion, old: Dictionary, delta: float) -> void:
	for id in motion.poses:
		var pose: Dictionary = motion.poses[id]
		check(Vector2(pose.position).is_finite() and Vector2(pose.render_position).is_finite(), "Free-route actor has a nonfinite position")
		if old.has(id):
			check(Vector2(pose.position).distance_to(old[id].position) <= AntMotion.SPEED * delta + 0.03, "Free-route actor jumped across soil")
			check(absf(angle_difference(old[id].angle, pose.angle)) <= AntMotion.TURN_SPEED * delta + 0.0001, "Free-route actor snapped its heading")

func mining_journey(speed: int) -> void:
	var c := fixture()
	var deposit := chamber(c, "NURSERY_ROOM", Vector2(-140, 620))
	var mine := chamber(c, "MINE_ROOM", Vector2(760, 660))
	if deposit < 0 or mine < 0:
		return
	chamber(c, "LIVING_ROOM", Vector2(-500, 600))
	var patch: Dictionary = c.resource_patches[0]
	patch.remaining = 4
	c._discover_resources()
	check(patch.discovered, "Excavated deposit did not become accessible")
	var agent: Dictionary = c.agents[0]
	agent.id = 2
	c.next_agent_id = 3
	agent.caste = "carrier"
	agent.slot = mine
	var motion := AntMotion.new()
	motion.update(c, c.agents, c.elapsed, 0)
	c.set_assignment_mode(true)
	check(c.assign_agent_to_room(agent.id, mine), "Miner assignment failed")
	var delta := float(speed) / 60.0
	var accumulator := 0.0
	var saw_mining := false
	var saw_cargo := false
	var walked := 0.0
	var aligned := false
	var released := false
	var walked_away := false
	for frame in int(ceil(145.0 / delta)):
		var prior: Dictionary = motion.poses.duplicate(true)
		accumulator += delta
		while accumulator >= Colony.STEP:
			accumulator -= Colony.STEP
			c.elapsed += Colony.STEP
			c.tick_workers()
		if patch.remaining == 0 and agent.cargo == 0 and agent.phase == "idle" and not released:
			c.unassign_agent(int(agent.id))
			c.set_assignment_mode(false)
			released = true
		motion.update(c, c.agents, c.elapsed, delta)
		bounded(motion, prior, delta)
		var pose: Dictionary = motion.poses[int(agent.id)]
		walked += Vector2(pose.position).distance_to(prior[int(agent.id)].position)
		if released and pose.position.distance_to(c.room_center(mine)) > 40:
			walked_away = true
			check(not pose.cargo, "Delivered clay followed a miner to its next chamber")
		saw_mining = saw_mining or pose.get("mining", false)
		saw_cargo = saw_cargo or (pose.cargo and pose.cargo_kind == "clay")
		if agent.phase.begins_with("mining_") and not aligned:
			var trip := agent.duplicate()
			for fraction in [0.0, 0.25, 0.5, 0.75, 1.0]:
				trip.travel = fraction
				var goal := motion._goal(c, trip, c.elapsed)
				check(motion.point(goal.branch, goal.distance).distance_to(c.mining_position(trip, fraction)) < 0.01, "Visible underground haul disagrees with actual mining route")
			aligned = true
	check(released and walked_away, "Delivered miner never left for a different living chamber")
	check(aligned and walked > 1200, "Underground carrier never traversed the wide nest")
	check(saw_mining and saw_cargo, "Underground mining or distinct clay cargo was never visible")
	check(is_equal_approx(c.clay_stock, 4) and patch.remaining == 0 and agent.cargo == 0, "Physical mining journey did not finish its finite deliveries")
	var frozen := motion.poses.duplicate(true)
	motion.update(c, c.agents, c.elapsed, 0)
	check(motion.poses == frozen, "Pausing mining changed its visible state")
	print("Wide mining %dx: walked %.1fpx with visible clay and real deposit" % [speed, walked])

func manual_journey(speed: int) -> void:
	var c := fixture()
	var guard := chamber(c, "GUARD_ROOM", Vector2(760, 660))
	var living := chamber(c, "LIVING_ROOM", Vector2(-500, 600))
	if guard < 0 or living < 0:
		return
	c.set_assignment_mode(true)
	var agent: Dictionary = c.agents[0]
	var motion := AntMotion.new()
	motion.update(c, c.agents, c.elapsed, 0)
	check(c.assign_agent_to_room(agent.id, guard), "Could not choose a manual guard chamber")
	var delta := float(speed) / 60.0
	var accumulator := 0.0
	var reached_guard := false
	var reached_living := false
	for frame in int(ceil(125.0 / delta)):
		var prior := motion.poses.duplicate(true)
		accumulator += delta
		while accumulator >= Colony.STEP:
			accumulator -= Colony.STEP
			c.elapsed += Colony.STEP
			c.tick_workers()
		motion.update(c, c.agents, c.elapsed, delta)
		bounded(motion, prior, delta)
		var pose: Dictionary = motion.poses[int(agent.id)]
		if not reached_guard and pose.get("guarding", false):
			check(pose.position.distance_to(c.room_center(guard)) < 40, "Assigned guard patrolled another chamber")
			reached_guard = true
			check(c.assign_agent_to_room(agent.id, living), "Could not redirect a stationed ant")
		if reached_guard and agent.phase == "room_service" and pose.get("tending_stock", false):
			reached_living = pose.position.distance_to(c.room_center(living)) < 40
	check(reached_guard and reached_living, "Manual staffing did not physically reach both selected rooms")

func free_excavation(speed: int) -> void:
	var c := fixture(2)
	c.set_work_priority("digging", 2)
	c.clay_stock = 4
	for ant in c.agents:
		ant.caste = "digger"
	var room := c.plan_room_at("PANTRY_ROOM", Vector2(850, 660))
	check(room >= 12, "Could not queue a long free excavation")
	if room < 0:
		return
	var motion := AntMotion.new()
	motion.update(c, c.agents, c.elapsed, 0)
	var delta := float(speed) / 60.0
	var samples := 0
	var close_samples := 0
	for frame in int(ceil(120.0 / delta)):
		var prior := motion.poses.duplicate(true)
		c.advance(delta)
		motion.update(c, c.agents, c.elapsed, delta)
		bounded(motion, prior, delta)
		var progress := float(c.room_at(room).progress)
		if progress >= 1:
			break
		if progress > 0.03 and c.working_diggers() > 0:
			for ant in c.agents:
				if ant.phase != "digging" or ant.work_delay > 0:
					continue
				samples += 1
				var pose: Dictionary = motion.poses[int(ant.id)]
				if pose.position.distance_to(c.work_front()) < 29:
					close_samples += 1
	check(float(c.room_at(room).progress) >= 1, "Long arbitrary excavation did not complete")
	check(samples > 20 and float(close_samples) / maxf(1, samples) > 0.88, "Long excavation front outran its visible diggers")
	check(c.lining_spent > 0 and is_equal_approx(c.clay_stock + c.lining_spent, 4), "Visible reinforced excavation lost its finite clay")
	print("Wide excavation %dx: %.1f%% of arrived work stays at the face" % [speed, 100.0 * close_samples / maxf(1, samples)])

func _initialize() -> void:
	for speed in [1, 16]:
		mining_journey(speed)
		manual_journey(speed)
		free_excavation(speed)
	if failures == 0:
		print("PASS: wide free-room routes, real underground return trips, visible mining and clay, manual room arrivals, bounded movement and pause at 1x/16x")
	quit(0 if failures == 0 else 1)
