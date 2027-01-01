extends SceneTree
const Sim = preload("res://scripts/colony.gd")
const Away = preload("res://scripts/offline_progress.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func ready_colony(count: int = 3):
	var colony = Sim.new()
	colony.chamber_ready = true
	colony.founding_progress = 1.0
	colony.founding_elapsed = Sim.FOUNDING_DURATION
	colony.workers = count
	colony.sync_agents()
	return colony

func _initialize() -> void:
	# Old/unstamped games do not receive an invented catch-up award.
	var fresh = Sim.new()
	var result: Dictionary = Away.apply(fresh, 1000)
	check(result.seconds == 0 and fresh.elapsed == 0, "Unstamped game advanced")
	check(fresh.saved_at == 1000 and not fresh.saved_paused, "Initial stamp not consumed")
	# Offline work is real simulation, bounded to five minutes at 1x.
	var growing = Sim.new()
	Away.stamp(growing, 1000, false)
	var food_before: float = growing.food
	result = Away.apply(growing, 1600)
	check(result.seconds == 300 and result.capped, "Offline cap not applied")
	check(growing.elapsed == 300 * Sim.BASE_TEMPO and growing.workers > 0, "Offline colony did not work")
	check(result.workers_delta == growing.workers, "Worker summary is incorrect")
	check(is_equal_approx(result.food_delta, growing.food - food_before), "Food summary is incorrect")
	check(growing.saved_at == 1600 and not growing.away_mode, "Away state leaked")
	var elapsed_before: float = growing.elapsed
	result = Away.apply(growing, 1600)
	check(result.seconds == 0 and growing.elapsed == elapsed_before, "Same absence was claimed twice")
	# Saving the consumed timestamp makes a subsequent Load idempotent too.
	check(growing.save_game("user://claimed_offline.json") == OK, "Could not persist claimed absence")
	var loaded = Sim.new()
	check(loaded.load_game("user://claimed_offline.json"), "Could not load claimed absence")
	result = Away.apply(loaded, 1600)
	check(result.seconds == 0 and loaded.elapsed == growing.elapsed, "Load replayed claimed absence")
	# A paused colony gains no catch-up, however long the app was closed.
	var paused = ready_colony()
	var paused_food: float = paused.food
	Away.stamp(paused, 1000, true)
	result = Away.apply(paused, 5000)
	check(result.paused and result.seconds == 0 and paused.elapsed == 0 and paused.food == paused_food, "Paused save progressed")
	check(paused.saved_at == 5000 and paused.saved_paused, "Pause state not preserved")
	Away.stamp(paused, 5010, false)
	result = Away.apply(paused, 5012)
	check(result.seconds == 2 and not result.paused and paused.elapsed == 2 * Sim.BASE_TEMPO, "Pause time was later awarded")
	# Clock rollback neither runs time backwards nor traps the game behind a
	# future stamp. Invalid clocks leave the last valid stamp intact.
	var rollback = ready_colony()
	Away.stamp(rollback, 1000, false)
	result = Away.apply(rollback, 990)
	check(result.seconds == 0 and rollback.elapsed == 0 and rollback.saved_at == 990, "Clock rollback was unsafe")
	result = Away.apply(rollback, 991)
	check(result.seconds == 1 and rollback.elapsed == Sim.BASE_TEMPO, "Clock rollback blocked later progress")
	for invalid in [NAN, INF, -1.0, 0.0]:
		result = Away.apply(rollback, invalid)
		check(result.seconds == 0 and rollback.saved_at == 991, "Invalid clock changed stamp")
	# No casualty occurs while absent, even when starting hungry on the surface
	# during a predator visit. Returning online restores a fresh grace window.
	var exposed = ready_colony(6)
	exposed.elapsed = 137
	exposed.food = 0
	exposed.gather_priority = false
	exposed.hunger_time = 300
	for agent in exposed.agents:
		agent.phase = "collect"
		agent.travel = 1.0
		agent.timer = 1.5
	Away.stamp(exposed, 1000, false)
	var losses_before: int = exposed.lost_workers
	result = Away.apply(exposed, 1300)
	check(result.seconds == 300 and exposed.workers == 6 and exposed.lost_workers == losses_before, "Offline danger killed a worker")
	check(exposed.hunger_time == 0 and not exposed.away_mode, "Lethal debt remained after resume")
	exposed.advance(Sim.STEP)
	check(exposed.workers == 6 and exposed.lost_workers == losses_before, "First resumed frame caused a lethal backlog")
	# A player returning midway through a visit missed its warning. That visit
	# stays nonlethal rather than spending a short contact deadline immediately.
	var missed_warning = ready_colony(6)
	missed_warning.elapsed = Sim.DANGER_START - 1.0
	for agent in missed_warning.agents:
		agent.phase = "collect"
		agent.travel = 1.0
		agent.timer = 60.0
	Away.stamp(missed_warning, 1000, false)
	result = Away.apply(missed_warning, 1000.0 + 18.0 / Sim.BASE_TEMPO)
	check(missed_warning.danger_active(), "Missed-warning fixture left active visit")
	missed_warning.advance(4)
	check(missed_warning.lost_workers == 0 and missed_warning.workers == 6, "Unwarned return visit killed a worker")
	# Metadata is absent in pre-v7 saves, so migration initializes instead of
	# interpreting the old colony age as wall-clock absence.
	var legacy: Dictionary = fresh.snapshot()
	legacy.version = 6
	legacy.erase("saved_at")
	legacy.erase("saved_paused")
	var file := FileAccess.open("user://legacy_offline.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy, "", true, true))
	file.close()
	check(loaded.load_game("user://legacy_offline.json"), "Could not migrate legacy timestamp")
	result = Away.apply(loaded, 2000)
	check(result.seconds == 0 and loaded.saved_at == 2000, "Legacy timestamp invented absence")
	if failures == 0:
		print("PASS: bounded offline work, no duplicate/load claim, pause, clock rollback, nonlethal absence, fresh recovery grace, legacy timestamps")
	quit(0 if failures == 0 else 1)
