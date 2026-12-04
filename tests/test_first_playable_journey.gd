extends SceneTree
func _initialize() -> void:
	var c := Colony.new()
	for i in 3:
		assert(c.plan_room(Colony.ROOM_TYPES[i], i))
	c.advance(24)
	assert(c.workers == 0 and c.brood.is_empty())
	c.advance(32)
	assert(c.workers >= 1)
	c.advance(1444)
	assert(c.completed("NURSERY_ROOM") == 1 and c.completed("PANTRY_ROOM") == 1 and c.completed("LIVING_ROOM") == 1)
	assert(c.workers >= 48 and c.workers <= 50 and c.food > 5)
	var before: float = c.food
	c.advance(300)
	assert(c.workers >= 48 and c.food > 5 and c.food >= before - 20)
	print("PASS: fresh queen, planned excavation, first workers, all three rooms, growth and sustained colony near fifty")
	quit()
