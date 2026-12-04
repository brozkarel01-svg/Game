extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	scene.set_process(false)
	scene.colony.advance(80)
	scene.enter_background()
	assert(scene._suspended)
	var before: float = scene.colony.elapsed
	scene._process(0.5)
	assert(scene.colony.elapsed == before)
	scene.colony.saved_at = Time.get_unix_time_from_system() - 120
	var losses: int = scene.colony.lost_workers
	scene.leave_background()
	assert(not scene._suspended)
	assert(scene.last_away_report.seconds >= 119.0 and scene.last_away_report.seconds <= 121.0)
	assert(scene.colony.lost_workers == losses)
	var after: float = scene.colony.elapsed
	scene.leave_background()
	assert(scene.colony.elapsed == after)
	scene._report_dialog.hide()
	scene._process(0.5)
	assert(scene.colony.elapsed == after) # no online catch-up on the resume frame
	for i in 4:
		scene._process(0.25)
	assert(scene.colony.elapsed > after)
	scene.paused = true
	scene.enter_background()
	scene.colony.saved_at = Time.get_unix_time_from_system() - 300
	after = scene.colony.elapsed
	scene.leave_background()
	assert(scene.colony.elapsed == after and scene.last_away_report.paused)
	assert(scene.paused and scene.colony.saved_paused)
	print("PASS: hidden freeze, safe resume, no duplicate event claim, no first-frame double count, persisted player pause")
	scene.free()
	quit()
