extends SceneTree
const Sim = preload("res://scripts/colony.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func fixture(count: int = 8):
	var c = Sim.new()
	c.chamber_ready = true
	c.founding_elapsed = Sim.FOUNDING_DURATION
	c.founding_progress = 1.0
	c.workers = count
	c.sync_agents()
	return c
func _initialize() -> void:
	# Hunger and humidity provide a recoverable slowdown, never instant brood loss.
	var c = fixture(3)
	c.gather_priority = false
	c.food = 0
	c.brood = [{"stage": 1, "age": 0.0}]
	check(c.development_factor() >= 0.15 and c.development_factor() < 0.5, "Hunger must slow rather than halt brood")
	c.advance(60)
	check(c.workers == 3 and c.lost_workers == 0, "Hunger grace killed a worker too early")
	c.food = 15
	c.humidity = 0.1
	check(c.development_factor() < 0.6, "Dry earth must slow development")
	c.advance(20)
	check(c.hunger_time == 0, "Feeding did not remove hunger exposure")
	c.humidity = 0.55
	check(is_equal_approx(c.development_factor(), 1), "Normal conditions did not restore development")
	# Every predictable danger has an explicit warning before its active period.
	c.elapsed = 180
	check(c.rain_warning() and not c.rain_active(), "Rain warning missing")
	c.elapsed = 195
	check(c.rain_active() and not c.rain_warning(), "Rain active boundary wrong")
	var climate_before: float = c.humidity
	c.advance(10)
	check(c.humidity > climate_before and c.condition_speed() < 1, "Rain should wet soil and slow work")
	c.elapsed = 220
	check(not c.rain_active(), "Rain did not end")
	c.food = 0.1
	check(c.food_warning(), "Low food warning missing")
	# A complete group can automatically repel a predator while solitary exposure hurts.
	var defenders = fixture(6)
	defenders.gather_priority = false
	check(defenders.dispatch_expedition() and defenders.expedition_size == 3, "Could not dispatch first group")
	check(defenders.reinforce_expedition() and defenders.expedition_size == 6, "Could not reinforce")
	for agent in defenders.agents:
		agent.phase = "combat"
		agent.travel = 1.0
	defenders.elapsed = 135
	defenders.advance(4)
	check(defenders.defeated_predators == 1 and defenders.lost_workers == 0, "Reinforced group failed to repel spider")
	defenders.agents[0].cargo = 2.0
	defenders.retreat_expedition()
	check(defenders.expedition_size == 0 and defenders.agents[0].phase == "return" and defenders.agents[0].cargo == 2, "Retreat lost cargo or left fighters assigned")
	check(not defenders.gather_priority, "Retreat changed foraging priority")
	var solo = fixture(1)
	check(not solo.dispatch_expedition(), "A single worker was dispatched as a group")
	solo.elapsed = 136
	solo.agents[0].phase = "collect"
	solo.agents[0].travel = 1.0
	solo.agents[0].timer = 100.0
	for i in 13:
		solo.elapsed = 136 + i * Sim.STEP
		solo.tick_danger()
	check(solo.workers == 1, "Predator ignored contact grace")
	for i in 8:
		solo.elapsed = 139.25 + i * Sim.STEP
		solo.tick_danger()
	check(solo.workers == 0 and solo.lost_workers == 1, "An exposed unprotected worker never suffered a casualty")
	# Safe absence applies to hunger and predators, with no lethal debt on resume.
	var away = fixture(3)
	away.away_mode = true
	away.gather_priority = false
	away.food = 0
	away.elapsed = 135
	away.hunger_time = 200
	for agent in away.agents:
		agent.phase = "combat"
		agent.expedition = true
		agent.travel = 1.0
	away.expedition_size = 3
	away.advance(300)
	check(away.lost_workers == 0 and away.workers >= 3 and away.defeated_predators == 0, "Away progress applied lethal combat or starvation")
	away.finish_away_progress()
	check(not away.away_mode and away.hunger_time == 0 and away.contact_time == 0, "Away progress retained lethal debt")
	away.advance(1)
	check(away.lost_workers == 0, "A lethal catch-up event happened after resume")
	# Full state and legacy saves migrate without enabling offline progress implicitly.
	away.saved_at = 12345.0
	away.saved_paused = true
	check(away.save_game("user://v1_survival.json") == OK, "Could not save v7")
	var restored = Sim.new()
	check(restored.load_game("user://v1_survival.json"), "Could not load v7")
	check(restored.snapshot() == away.snapshot(), "V7 survival state did not round-trip")
	var old: Dictionary = restored.snapshot()
	old.version = 6
	old.surface_food -= float(restored.surface_site_at(Sim.RAIN_SEED_SITE_ID).remaining)
	old.erase("surface_sites")
	for key in ["saved_at", "saved_paused", "hunger_time", "humidity", "starvation_clock", "contact_time", "enemy_health", "enemy_cycle", "defeated_predators", "expedition_size"]:
		old.erase(key)
	for agent in old.agents:
		agent.erase("expedition")
		agent.phase = "idle"
	var file := FileAccess.open("user://legacy6.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(old, "", true, true))
	file.close()
	check(restored.load_game("user://legacy6.json") and restored.saved_at == 0 and restored.expedition_size == 0, "V6 migration failed")
	# One nursery + pantry + living room sustains approximately fifty ants.
	var thriving = fixture(8)
	for i in 3:
		thriving.plan_room(Sim.ROOM_TYPES[i], i)
		thriving.rooms[i].progress = 1.0
	thriving.food = 35
	thriving.advance(1200)
	check(thriving.population_capacity() == 50 and thriving.food_capacity() == 120, "First-playable room capacities wrong")
	check(thriving.workers >= 48 and thriving.workers <= 50 and thriving.food > 5, "Colony could not reach a sustainable fifty workers: %d workers, %.2f food" % [thriving.workers, thriving.food])
	var stock: float = thriving.food
	thriving.advance(300)
	check(thriving.workers >= 48 and thriving.food > 5 and thriving.food >= stock - 20, "Mature colony is not stable")
	if failures == 0:
		print("PASS: recoverable hunger/climate, weather warnings, dispatch/reinforce/retreat, combat grace and victory, safe away progress, v7 saves/migration, sustainable fifty workers")
	quit(0 if failures == 0 else 1)
