extends SceneTree
const Sim = preload("res://scripts/colony.gd")
const Motion = preload("res://scripts/ant_motion.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	for speed in [1, 4]:
		run_journey(speed)
	if failures == 0:
		print("PASS: 50-worker cached routes, expedition/reinforcement journey, visible automatic combat, retreat, bounded 1x/4x movement and paused presentation")
	quit(0 if failures == 0 else 1)

func run_journey(speed: int) -> void:
	var colony = Sim.new()
	colony.chamber_ready = true
	colony.founding_progress = 1.0
	colony.founding_elapsed = Sim.FOUNDING_DURATION
	colony.elapsed = 115.0
	colony.workers = 50
	colony.food = 100.0
	colony.gather_priority = false
	colony.plan_room("PANTRY_ROOM", 1)
	colony.plan_room("LIVING_ROOM", 2)
	for room in colony.rooms:
		room.progress = 1.0
	colony.sync_agents()
	check(colony.dispatch_expedition(), "Could not dispatch initial expedition")
	var motion = Motion.new()
	motion.update(colony, colony.agents, colony.elapsed, 0)
	var first_id: int = colony.agents[0].id
	var start: Vector2 = motion.poses[first_id].position
	var prior: Dictionary = motion.poses.duplicate(true)
	var delta := speed / 60.0
	var reinforced := false
	var retreated := false
	var reached_surface := false
	var fought := false
	var distance := 0.0
	var max_frame := 0.0
	for frame in int(40.0 / delta):
		var age := frame * delta
		if not reinforced and age >= 3:
			check(colony.reinforce_expedition(), "Could not reinforce expedition")
			reinforced = true
		if not retreated and age >= 24:
			colony.retreat_expedition()
			retreated = true
		colony.advance(delta)
		motion.update(colony, colony.agents, colony.elapsed, delta)
		for id in motion.poses:
			var pose: Dictionary = motion.poses[id]
			if prior.has(id):
				var step: float = pose.position.distance_to(prior[id].position)
				max_frame = maxf(max_frame, step)
				check(step <= Motion.SPEED * delta + 0.02, "Actor teleported during expedition or retreat")
				if id == first_id:
					distance += step
			if id == first_id and pose.position.y < 275:
				reached_surface = true
			fought = fought or pose.get("fighting", false)
		prior = motion.poses.duplicate(true)
	check(reinforced and retreated, "Journey did not reach command transitions")
	check(reached_surface and distance > 400, "Expedition did not actually walk to the surface and back")
	check(fought, "No visible guard reached automatic combat")
	check(colony.expedition_size == 0, "Retreat did not clear expedition assignment")
	for agent in colony.agents:
		check(not agent.get("expedition", false), "Retreat left a worker assigned to expedition")
	var poses: Dictionary = motion.poses.duplicate(true)
	motion.update(colony, colony.agents, colony.elapsed, 0)
	check(motion.poses == poses, "Paused combat presentation changed")
	print("Expedition %dx, %d workers: max frame %.3fpx, walked %.1fpx" % [speed, colony.workers, max_frame, distance])
