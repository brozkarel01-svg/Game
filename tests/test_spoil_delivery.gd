extends SceneTree

func verify_hauling(workers: int) -> void:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.founding_progress = 1.0
	colony.workers = workers
	colony.sync_agents()
	colony.set_work_priority("foraging", 0)
	assert(colony.plan_room("PANTRY_ROOM", 0))
	var motion := AntMotion.new()
	var initial := colony.mound_volume()
	var deliveries := 0
	var loaded := false
	var crossed_mouth := false
	var saved_trip := false
	var delta := 1.0 / 30.0
	for frame in 5400:
		# Keep the solo case solo so the same digger must resume digging.
		colony.lay_clock = 0.0
		var before := colony.mound_volume()
		var waiting_at_pile: Array[int] = []
		for agent in colony.agents:
			if agent.phase == "spoil" and agent.travel >= 1.0:
				waiting_at_pile.append(int(agent.id))
		colony.advance(delta)
		motion.update(colony, colony.agents, colony.elapsed + colony.accumulator, delta)
		if colony.mound_volume() > before + 0.000001:
			assert(not waiting_at_pile.is_empty(), "The mound grew before a loaded worker reached it")
			var visible := false
			for id in waiting_at_pile:
				visible = visible or Vector2(motion.poses[id].position).distance_to(Colony.SPOIL_PILE) < 14
			assert(visible, "The mound grew before the carrier visibly reached it")
			deliveries += 1
		for agent in colony.agents:
			if agent.phase != "spoil":
				continue
			var pose: Dictionary = motion.poses[int(agent.id)]
			assert(pose.cargo and pose.cargo_kind == "soil" and not pose.working, "A travelling carrier has no soil or still digs")
			loaded = loaded or Vector2(pose.position).y > MapLayout.GROUND_Y
			crossed_mouth = crossed_mouth or Vector2(pose.position).distance_to(NestArt.SURFACE_OPENING) < 3.0
			if not saved_trip and agent.travel > 0.15 and agent.travel < 0.8:
				var backup := ColonyBackup.decode(ColonyBackup.encode(colony, true, 0.0))
				assert(backup.ok)
				var restored: Colony = backup.candidate
				assert(is_equal_approx(restored.mound_volume(), colony.mound_volume()))
				assert(restored.agents.any(func(carrier): return carrier.phase == "spoil" and is_equal_approx(carrier.travel, agent.travel)))
				saved_trip = true
		if colony.completed("PANTRY_ROOM") == 1 and is_equal_approx(colony.excavated_volume(), colony.mound_volume()):
			break
	assert(loaded and crossed_mouth and saved_trip and deliveries >= 4, "A new room did not send at least four saveable soil trips through the opening")
	assert(is_equal_approx(colony.mound_volume() - initial, Colony.room_volume("PANTRY_ROOM")), "Room soil was lost or counted twice")
	assert(colony.completed("PANTRY_ROOM") == 1 and colony.workers == workers)

func _initialize() -> void:
	verify_hauling(8)
	verify_hauling(1)
	print("PASS: more visible soil trips, arrival-based mound growth, solo excavation and mid-trip restore")
	quit()
