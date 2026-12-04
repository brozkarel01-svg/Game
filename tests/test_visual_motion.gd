extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.colony.chamber_ready = true
	scene.colony.founding_progress = 1.0
	scene.colony.founding_elapsed = Colony.FOUNDING_DURATION
	scene.colony.workers = 1
	scene.colony.sync_agents()
	scene.colony.agents[0].phase = "outbound"
	scene.colony.agents[0].travel = 0.2
	scene.colony.advance(Colony.STEP)
	var current: float = scene.colony.agents[0].travel
	var start: float = scene.visual_agent(0).travel
	assert(is_equal_approx(start, 0.2))
	var physical: Dictionary = scene.colony.snapshot()
	scene.colony.advance(Colony.STEP * 0.5)
	var halfway: float = scene.visual_agent(0).travel
	assert(halfway > start and halfway < current)
	assert(scene.colony.snapshot() == physical)
	scene.colony.advance(Colony.STEP * 0.25)
	var later: float = scene.visual_agent(0).travel
	assert(later > halfway and later < current)
	scene.colony.advance(Colony.STEP * 0.25)
	assert(is_equal_approx(scene.visual_agent(0).travel, current))
	# Pause freezes animation time and interpolated motion as well as simulation.
	scene.paused = true
	var clock: float = scene.visual_time()
	var position: float = scene.visual_agent(0).travel
	scene._process(0.2)
	assert(scene.visual_time() == clock and scene.visual_agent(0).travel == position)
	# Loading a new timeline must discard interpolation from the prior colony.
	scene.reset_visuals()
	assert(scene.visual_agent(0).travel == scene.colony.agents[0].travel)
	print("PASS: movement between fixed ticks, continuous tick boundaries, no simulation mutation, paused visuals, reset on load")
	scene.free()
	quit()
