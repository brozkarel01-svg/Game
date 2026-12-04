extends SceneTree
const Sim = preload("res://scripts/colony.gd")

func _initialize() -> void:
	var c = Sim.new()
	c.chamber_ready = true
	c.founding_progress = 1
	c.workers = 1
	c.food = 10
	c.advance(0.25)
	assert(c.agents[0].phase == "outbound")
	assert(c.delivered == 0 and c.food < 10)
	for i in 100:
		if c.agents[0].cargo > 0:
			break
		c.advance(0.25)
	assert(c.agents[0].cargo == 2 and c.agents[0].phase == "return")
	assert(c.delivered == 0)
	assert(c.save_game("user://carrying.json") == OK)
	var restored = Sim.new()
	assert(restored.load_game("user://carrying.json"))
	assert(restored.snapshot() == c.snapshot())
	c.gather_priority = false
	restored.gather_priority = false
	c.advance(30)
	restored.advance(30)
	assert(restored.snapshot() == c.snapshot())
	assert(c.delivered == 2 and c.agents[0].cargo == 0)
	var delivered_before: float = c.delivered
	c.advance(10)
	assert(c.delivered == delivered_before)
	# A full store must not delete carried food or overfill capacity.
	var full = Sim.new()
	full.workers = 1
	full.sync_agents()
	full.gather_priority = false
	full.food = full.food_capacity()
	full.agents[0].phase = "deliver"
	full.agents[0].cargo = 2.0
	full.tick_workers()
	assert(full.agents[0].cargo == 2 and full.delivered == 0)
	full.food -= 1
	full.tick_workers()
	assert(full.agents[0].cargo == 1 and full.food == full.food_capacity())
	full.food -= 1
	full.tick_workers()
	assert(full.agents[0].cargo == 0 and full.delivered == 2)
	# Construction must never steal a worker already carrying food.
	assert(restored.plan_room("PANTRY_ROOM", 0))
	restored.agents[0].phase = "return"
	restored.agents[0].travel = 0.5
	restored.agents[0].cargo = 2.0
	restored.tick_workers()
	assert(restored.agents[0].phase == "return" and restored.agents[0].cargo == 2)
	# Version 2 gets fresh idle worker states without changing colony resources.
	var data: Dictionary = restored.snapshot()
	data.version = 2
	for key in ["agents", "surface_food", "delivered"]:
		data.erase(key)
	var file := FileAccess.open("user://version2.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()
	var legacy = Sim.new()
	assert(legacy.load_game("user://version2.json"))
	assert(legacy.food == restored.food and legacy.agents.is_empty())
	legacy.advance(0.25)
	assert(legacy.agents.size() == legacy.workers)
	print("PASS: physical collection, delivery-only income, carrying save/load, priority off, full stores, no task theft, v2 migration")
	quit()
