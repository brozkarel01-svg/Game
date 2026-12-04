extends SceneTree
const Sim = preload("res://scripts/colony.gd")

func write_save(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()

func test_founding() -> void:
	var preview = Sim.new()
	var untouched: Dictionary = preview.snapshot()
	for sample in [[0.0, "approach"], [3.0, "tunnel"], [12.0, "chamber"], [20.0, "settle"], [22.0, "ready"]]:
		assert(preview.founding_phase(sample[0]) == sample[1])
	assert(preview.founding_tunnel_progress(3.0) == 0)
	assert(preview.founding_tunnel_progress(7.5) == 0.5)
	assert(preview.founding_tunnel_progress(12.0) == 1)
	assert(preview.founding_chamber_progress(12.0) == 0)
	assert(preview.founding_chamber_progress(16.0) == 0.5)
	assert(preview.founding_chamber_progress(20.0) == 1)
	assert(preview.snapshot() == untouched)
	# Every phase survives saving, and continues identically after restoration.
	for sample in [[1.5, "approach"], [7.5, "tunnel"], [16.0, "chamber"], [21.0, "settle"], [22.0, "ready"]]:
		var c = Sim.new()
		c.advance(sample[0])
		assert(c.founding_phase() == sample[1])
		assert(c.brood.is_empty() and c.workers == 0)
		assert(c.save_game("user://founding_phase.json") == OK)
		var restored = Sim.new()
		assert(restored.load_game("user://founding_phase.json"))
		assert(restored.snapshot() == c.snapshot())
		c.advance(26.0 - sample[0])
		restored.advance(26.0 - sample[0])
		assert(restored.snapshot() == c.snapshot())
		assert(c.count_stage(0) == 1)
	var c = Sim.new()
	c.advance(Sim.FOUNDING_DURATION - Sim.STEP)
	assert(not c.chamber_ready and c.brood.is_empty())
	c.advance(Sim.STEP)
	assert(c.chamber_ready and c.founding_progress == 1 and c.brood.is_empty())
	c.advance(3.0 - Sim.STEP)
	assert(c.brood.is_empty())
	c.advance(Sim.STEP)
	assert(c.count_stage(0) == 1)
	# Render snapshots are captured after consuming the step but before mutation.
	var observed: Array = []
	var stepped = Sim.new()
	var capture := func(): observed.append([stepped.elapsed, stepped.accumulator])
	stepped.before_tick.connect(capture)
	stepped.advance(0.5)
	stepped.before_tick.disconnect(capture)
	assert(observed == [[0.0, 0.25], [0.25, 0.0]])

func test_founding_migration() -> void:
	for version in [1, 2, 3, 4]:
		var old: Dictionary = Sim.new().snapshot()
		old.version = version
		old.elapsed = 3.0
		old.founding_progress = 0.5
		old.erase("founding_elapsed")
		write_save("user://old_founding.json", old)
		var migrated = Sim.new()
		assert(migrated.load_game("user://old_founding.json"))
		assert(migrated.founding_phase() == "chamber")
		assert(migrated.founding_tunnel_progress() == 1)
		assert(migrated.founding_chamber_progress() == 0.5)
		assert(migrated.elapsed == 3.0 and migrated.founding_elapsed == 16.0)
		migrated.advance(6.0 - Sim.STEP)
		assert(not migrated.chamber_ready and migrated.brood.is_empty())
		migrated.advance(Sim.STEP)
		assert(migrated.chamber_ready and migrated.brood.is_empty())
		old.chamber_ready = true
		old.founding_progress = 1.0
		old.elapsed = 60.0
		old.workers = 1
		write_save("user://old_founding.json", old)
		assert(migrated.load_game("user://old_founding.json"))
		assert(migrated.founding_phase() == "ready" and migrated.founding_elapsed == Sim.FOUNDING_DURATION)
		assert(migrated.workers == 1 and migrated.elapsed == 60.0)
	# Invalid new timing fields must leave an existing colony untouched.
	var target = Sim.new()
	target.advance(7.5)
	var before: Dictionary = target.snapshot()
	for invalid in [-0.25, Sim.FOUNDING_DURATION + 0.25, "tunnel"]:
		var corrupt: Dictionary = before.duplicate(true)
		corrupt.founding_elapsed = invalid
		write_save("user://bad_founding.json", corrupt)
		assert(not target.load_game("user://bad_founding.json"))
		assert(target.snapshot() == before)

func _initialize() -> void:
	test_founding()
	test_founding_migration()
	var c = Sim.new()
	assert(c.workers == 0 and not c.chamber_ready)
	c.advance(Sim.FOUNDING_DURATION)
	assert(c.chamber_ready)
	c.advance(3)
	assert(c.count_stage(0) == 1)
	c.advance(8)
	assert(c.count_stage(1) == 1)
	c.advance(12)
	assert(c.count_stage(2) == 1)
	c.advance(10)
	assert(c.workers == 1)
	c.advance(25)
	assert(c.workers >= 3)
	assert(c.save_game("user://test_colony.json") == OK)
	var restored = Sim.new()
	assert(restored.load_game("user://test_colony.json"))
	assert(restored.snapshot() == c.snapshot())
	var before: float = c.food
	c.gather_priority = false
	c.advance(1)
	assert(c.food < before)
	var a = Sim.new()
	var b = Sim.new()
	a.advance(120)
	for i in 480:
		b.advance(0.25)
	assert(a.snapshot() == b.snapshot())
	print("PASS: founding phases, no early eggs, phase saves, legacy migration, brood stages, workers, save/load, priority, deterministic steps")
	quit()
