extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)

func fixture() -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.founding_progress = 1.0
	c.elapsed = 90
	c.workers = 2
	c.food = c.food_capacity()
	c.sync_agents()
	var kinds := ["NURSERY_ROOM", "PANTRY_ROOM", "LIVING_ROOM", "VENTILATION_ROOM", "NURSERY_ROOM", "REFUSE_ROOM", "LIVING_ROOM", "PANTRY_ROOM", "PROCESSING_ROOM", "REARING_ROOM", "GUARD_ROOM", "PANTRY_ROOM"]
	for slot in MapLayout.SLOT_COUNT:
		check(c.plan_room(kinds[slot], slot), "Could not plan ancestor-ordered room")
		c.rooms[-1].progress = 1.0
	c.carcass_position = Vector2(450, 250)
	c.carcass_remaining = 12.0
	return c

func _initialize() -> void:
	for multiplier in [1, 2, 4, 8, 16]:
		var c := fixture()
		var motion := AntMotion.new()
		var carrier: Dictionary = c.agents[0]
		carrier.slot = c.processing_slot()
		carrier.phase = "carcass_outbound"
		carrier.cargo_kind = "protein"
		carrier.carcass_x = c.carcass_position.x
		carrier.carcass_y = c.carcass_position.y
		carrier.travel = 0.0
		var other: Dictionary = c.agents[1]
		other.slot = 8
		other.phase = "idle"
		motion.update(c, c.agents, c.elapsed, 0)
		check(motion.path(8).size() > NestArt.room_tunnel(MapLayout.room_center(8)).size(), "Deep branch omits ancestors")
		check(motion.path(8)[-1].is_equal_approx(MapLayout.room_center(8)), "Deep branch ends outside room")
		# The visible route and simulation must agree for every depot depth.
		for slot in MapLayout.SLOT_COUNT:
			for kind in ["plant", "protein"]:
				var trip := carrier.duplicate()
				trip.slot = slot
				trip.phase = "outbound" if kind == "plant" else "carcass_outbound"
				trip.cargo_kind = kind
				for fraction in [0.0, 0.25, 0.5, 0.75, 1.0]:
					trip.travel = fraction
					var goal := motion._goal(c, trip, c.elapsed)
					check(motion.point(int(goal.branch), goal.distance).distance_to(c.worker_route_position(trip, fraction)) < 0.01, "Visible route disagrees with the simulation at slot %d" % slot)
		var delta := Colony.BASE_TEMPO * float(multiplier) / 60.0
		var last: Dictionary = {}
		var walked := 0.0
		var visible_protein := false
		var processing_seen := false
		var delivered := false
		var timer := 0.0
		for frame in int(ceil(65.0 / delta)):
			var route_length := c.worker_route_length(carrier)
			match carrier.phase:
				"carcass_outbound":
					carrier.travel = minf(1, carrier.travel + Colony.WALK_SPEED * delta / route_length)
					if carrier.travel >= 1:
						carrier.phase = "carcass_collect"
						timer = 1.5
				"carcass_collect":
					timer -= delta
					if timer <= 0:
						carrier.cargo = 2.0
						carrier.phase = "return"
				"return":
					carrier.travel = maxf(0, carrier.travel - Colony.WALK_SPEED * delta / route_length)
					if carrier.travel <= 0:
						carrier.phase = "processing"
						carrier.cargo = 0.0
						delivered = true
			c.elapsed += delta
			motion.update(c, c.agents, c.elapsed, delta)
			for id in motion.poses:
				var pose: Dictionary = motion.poses[id]
				if last.has(id):
					var step: float = pose.position.distance_to(last[id])
					check(step <= AntMotion.SPEED * delta + 0.02, "Expanded worker teleported at %dx" % multiplier)
					if id == carrier.id:
						walked += step
				last[id] = pose.position
			var pose: Dictionary = motion.poses[int(carrier.id)]
			visible_protein = visible_protein or (pose.cargo and pose.cargo_kind == "protein")
			processing_seen = processing_seen or pose.processing
		check(delivered and walked > 200, "Expanded haul never reached its destination")
		check(visible_protein, "Protein cargo never appeared as its own kind")
		check(processing_seen, "Processing work never became visible in the processing chamber")
		# Switching deep jobs must return through the excavated branches.
		other.slot = c.refuse_slot()
		other.phase = "cleaning"
		var cleaning_seen := false
		for frame in int(ceil(24.0 / delta)):
			c.elapsed += delta
			var previous: Vector2 = motion.poses[int(other.id)].position
			motion.update(c, c.agents, c.elapsed, delta)
			var pose: Dictionary = motion.poses[int(other.id)]
			check(pose.position.distance_to(previous) <= AntMotion.SPEED * delta + 0.02, "Deep job switch teleported")
			if not pose.local:
				check(pose.position.distance_to(motion.point(int(pose.branch), pose.distance)) < 0.01, "Deep worker left the excavated route")
			cleaning_seen = cleaning_seen or pose.cleaning
		check(cleaning_seen, "Cleaning work never reached the refuse room")
		# Replacing a corpse must retain the path of a returning visible carrier.
		var old_branch := motion._protein_branch
		c.carcass_position = Vector2(390, 249)
		carrier.phase = "carcass_outbound"
		carrier.travel = 0.9
		motion.update(c, c.agents, c.elapsed, delta)
		check(motion._protein_branch != old_branch, "New corpse reused a different source's cached endpoint")
		var retained_goal := motion._goal(c, carrier, c.elapsed)
		check(motion.path(int(retained_goal.branch))[-1].is_equal_approx(Vector2(carrier.carcass_x, carrier.carcass_y)), "Returning carrier lost its own corpse snapshot route")
		var before: Dictionary = motion.poses.duplicate(true)
		motion.update(c, c.agents, c.elapsed, 0)
		check(motion.poses == before, "Paused expanded motion changed")
		print("Expanded motion %dx: continuous haul %.1fpx, protein and processing visible" % [multiplier, walked])
	if failures == 0:
		print("PASS: twelve-room routes, ancestor access, actual protein hauling, processing, cleaning, source replacement and 1x/2x/4x/8x/16x continuity")
	quit(0 if failures == 0 else 1)
