extends SceneTree
const Sim = preload("res://scripts/colony.gd")

func ready_colony(count: int = 3):
	var c = Sim.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.workers = count
	c.sync_agents()
	c.gather_priority = false
	return c

func _initialize() -> void:
	# Unfinished cancellation releases the plot without shrinking surface spoil.
	var cancel = ready_colony()
	assert(cancel.plan_room("NURSERY_ROOM", 0))
	cancel.rooms[0].progress = 0.4
	var before: float = cancel.excavated_volume()
	assert(cancel.request_removal(0))
	assert(cancel.rooms.is_empty() and is_equal_approx(cancel.excavated_volume(), before))
	assert(cancel.plan_room("LIVING_ROOM", 0))
	assert(not cancel.request_removal(-1) and not cancel.request_removal(3))
	assert(not cancel.request_removal(2))
	# A finished pantry loses benefits immediately but is backfilled by workers.
	var c = ready_colony()
	assert(c.plan_room("PANTRY_ROOM", 0))
	c.rooms[0].progress = 1.0
	c.food = 55.0
	c.agents[0].slot = 0
	c.agents[0].phase = "return"
	c.agents[0].travel = 0.7
	c.agents[0].cargo = 2.0
	before = c.excavated_volume()
	assert(c.request_removal(0))
	assert(c.rooms[0].removing and c.food_capacity() == 40)
	assert(c.storage_slot() == -1 and c.agents[0].slot == -1)
	assert(c.agents[0].cargo == 2 and c.food == 55)
	assert(not c.request_removal(0))
	c.advance(1)
	assert(c.rooms[0].progress == 1 and c.working_diggers() == 0)
	for i in 160:
		if c.rooms[0].progress < 1:
			break
		c.advance(Sim.STEP)
	assert(c.rooms[0].progress < 1 and c.rooms[0].progress > 0)
	assert(is_equal_approx(c.excavated_volume(), before))
	assert(c.save_game("user://removing.json") == OK)
	var restored = Sim.new()
	assert(restored.load_game("user://removing.json"))
	assert(restored.rooms[0].removing and restored.food > restored.food_capacity())
	assert(restored.agents[0].cargo == 2)
	assert(is_equal_approx(restored.excavated_volume(), before))
	for i in 160:
		if c.rooms.is_empty():
			break
		c.advance(Sim.STEP)
	assert(c.rooms.is_empty())
	assert(c.food > 40 and c.agents[0].cargo == 2)
	assert(is_equal_approx(c.excavated_volume(), before))
	# Existing ants remain after housing removal; capacity only stops new births.
	var housing = ready_colony(12)
	assert(housing.plan_room("LIVING_ROOM", 1))
	housing.rooms[0].progress = 1.0
	assert(housing.population_capacity() == 50)
	assert(housing.request_removal(1))
	assert(housing.population_capacity() == 8 and housing.workers == 12)
	# Warning precedes danger. Only one physically exposed worker may be lost.
	var danger = ready_colony()
	danger.elapsed = 120
	assert(danger.danger_warning() and not danger.danger_active())
	danger.elapsed = 132
	assert(danger.danger_active() and not danger.danger_warning())
	danger.elapsed = 137
	for agent in danger.agents:
		agent.phase = "collect"
		agent.travel = 1.0
		agent.cargo = 2.0
	# Contact is recoverable at first; casualties require sustained exposure.
	for i in 14:
		danger.tick_danger()
	assert(danger.lost_workers == 1 and danger.workers == 2 and danger.agents.size() == 2)
	assert(danger.agents[0].cargo == 2 and danger.agents[1].cargo == 2)
	danger.tick_danger()
	assert(danger.workers == 2)
	assert(danger.save_game("user://spider.json") == OK)
	assert(restored.load_game("user://spider.json"))
	restored.tick_danger()
	assert(restored.lost_workers == 1 and restored.workers == 2)
	danger.elapsed = 150
	assert(not danger.danger_active() and not danger.danger_warning())
	# Switching foraging off during warning lets workers return before arrival.
	var sheltered = ready_colony()
	sheltered.elapsed = 120
	for agent in sheltered.agents:
		agent.phase = "collect"
		agent.travel = 1.0
		agent.timer = 1.5
	sheltered.advance(30)
	assert(sheltered.lost_workers == 0)
	print("PASS: cancellation, worker backfill, overflow preservation, cargo reroute, housing, warning/retreat, one casualty, attack save/load")
	quit()
