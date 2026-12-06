extends SceneTree
const Sim = preload("res://scripts/colony.gd")

# JSON parsing can shift a floating point value by one ULP. Keep every
# structural field exact and compare physical quantities far below game units.
func same_state(a: Variant, b: Variant) -> bool:
	if a is float and b is float:
		return absf(a - b) < 0.0000000001
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not same_state(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for index in a.size():
			if not same_state(a[index], b[index]):
				return false
		return true
	return a == b

func _initialize() -> void:
	var c = Sim.new()
	assert(c.plan_room("PANTRY_ROOM", 0))
	assert(c.plan_room("NURSERY_ROOM", 1))
	assert(c.plan_room("LIVING_ROOM", 2))
	assert(not c.plan_room("LIVING_ROOM", 0))
	assert(not c.plan_room("INVALID", 2))
	assert(not c.plan_room("LIVING_ROOM", 3))
	c.advance(35)
	assert(c.rooms[0].progress == 0 and c.workers == 0)
	assert(c.food_capacity() == 40 and c.population_capacity() == 8)
	assert(is_equal_approx(c.excavated_volume(), 0.3))
	while c.workers == 0:
		c.advance(Sim.STEP)
	c.advance(Sim.STEP)
	assert(c.workers > 0 and c.rooms[0].progress == 0)
	assert(c.diggers() > 0 and c.working_diggers() == 0)
	for i in 160:
		if c.rooms[0].progress > 0:
			break
		c.advance(Sim.STEP)
	assert(c.rooms[0].progress > 0 and c.rooms[0].progress < 1)
	assert(c.rooms[1].progress == 0)
	assert(c.save_game("user://room_test.json") == OK)
	var restored = Sim.new()
	assert(restored.load_game("user://room_test.json"))
	assert(same_state(restored.snapshot(), c.snapshot()))
	assert(is_equal_approx(restored.excavated_volume(), c.excavated_volume()))
	# Loaded workers pause excavation while carrying soil to the surface.
	for i in 1200:
		c.advance(Sim.STEP)
		restored.advance(Sim.STEP)
		if c.completed("LIVING_ROOM") == 1:
			break
	assert(same_state(restored.snapshot(), c.snapshot()))
	assert(c.completed("PANTRY_ROOM") == 1)
	assert(c.completed("NURSERY_ROOM") == 1)
	assert(c.completed("LIVING_ROOM") == 1)
	assert(c.food_capacity() == 120 and c.population_capacity() == 50)
	assert(c.diggers() == 0)
	var finished_volume: float = c.excavated_volume()
	assert(finished_volume > 3)
	c.advance(10)
	assert(c.excavated_volume() == finished_volume)
	var old: Dictionary = c.snapshot()
	old.version = 1
	old.erase("rooms")
	old.workers = 3
	var file := FileAccess.open("user://legacy_test.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(old, "", true, true))
	file.close()
	assert(restored.load_game("user://legacy_test.json"))
	assert(restored.rooms.is_empty() and restored.workers == 3)
	print("PASS: room plans, invalid sites, no workers no digging, queue order, partial progress, benefits, mid-dig save/load, legacy saves")
	quit()
