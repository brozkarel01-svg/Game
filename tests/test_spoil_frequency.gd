extends SceneTree

func measure(workers: int, passage: bool) -> void:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = workers
	c.food = 40
	c.sync_agents()
	c.set_work_priority("foraging", 0)
	if passage:
		assert(c.plan_room("PANTRY_ROOM", 0))
		c.room_at(0).progress = 1.0
		assert(c.plan_room("NURSERY_ROOM", 1, 0))
		c.room_at(1).progress = 1.0
		assert(c.plan_room("PANTRY_ROOM", 2))
		c.room_at(2).progress = 1.0
		c.refresh_topology()
		assert(c.plan_connection(1, 2))
	else:
		assert(c.plan_room("PANTRY_ROOM", 0))
	var initial := c.mound_volume()
	var initial_time := c.elapsed
	var finish := -1.0
	var trips := 0
	var delivered := 0.0
	var saved_trip := false
	for tick in 2400:
		c.lay_clock = 0.0
		var waiting: Array[int] = []
		for agent in c.agents:
			if agent.phase == "spoil" and agent.travel >= 1.0:
				waiting.append(int(agent.id))
		var before := c.mound_volume()
		if not saved_trip:
			for agent in c.agents:
				if agent.phase == "spoil" and agent.travel > 0.2 and agent.travel < 0.8:
					var backup := ColonyBackup.decode(ColonyBackup.encode(c, true, 0.0))
					assert(backup.ok)
					assert(is_equal_approx(backup.candidate.mound_volume(), before))
					var restored: Colony = backup.candidate
					assert(restored.agents.any(func(carrier): return carrier.phase == "spoil" and is_equal_approx(carrier.travel, agent.travel) and is_equal_approx(carrier.cargo, agent.cargo)))
					c = restored
					saved_trip = true
					break
		c.advance(Colony.STEP)
		for id in waiting:
			if not c.agents.any(func(agent): return int(agent.id) == id and agent.phase == "spoil"):
				trips += 1
		delivered += maxf(0, c.mound_volume() - before)
		if c.active_job().is_empty() and finish < 0:
			finish = c.elapsed - initial_time
		if finish >= 0 and is_equal_approx(c.excavated_volume(), c.mound_volume()):
			break
	assert(saved_trip and finish > 0 and is_equal_approx(c.excavated_volume(), c.mound_volume()))
	assert(is_equal_approx(c.mound_volume() - initial, 0.25 if passage else Colony.room_volume("PANTRY_ROOM")))
	# Preview 9 baseline, same fixture (one/two/eight workers respectively):
	# Room: 5 trips, 135.50/70.75/70.75 s to build. Passage: 2/1/1,
	# 62.75/18.25/18.25 s. Small colonies cannot parallelise the haul.
	var expected := 2 if passage else (6 if workers <= 2 else 9)
	var deadline := (80.0 if workers == 1 else 24.0) if passage else (170.0 if workers == 1 else 85.0)
	assert(trips >= expected, "Soil trips must become more frequent without losing material")
	assert(finish <= deadline, "Excavation must not be disproportionately delayed")
	print("METRIC workers=%d passage=%s trips=%d finish=%.2f total=%.2f delivered=%.3f" % [workers, passage, trips, finish, c.elapsed-initial_time, delivered])

func _initialize() -> void:
	for workers in [1, 2, 8]:
		measure(workers, false)
		measure(workers, true)
	print("PASS: soil frequency fixtures")
	quit()
