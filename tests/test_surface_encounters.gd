extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func colony(ants: int, soldiers: int = 0) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = ants
	c.food = 30.0
	c.sync_agents()
	for i in soldiers:
		c.agents[i].caste = "soldier"
	return c

# Put the clock at the start of the given visit's stay.
func arrive(c: Colony, cycle: int) -> void:
	c.elapsed = c.encounter_start(cycle) + Colony.DANGER_WARNING

func find_visit(c: Colony, kind: String) -> int:
	for cycle in range(1, 40):
		if c.encounter_kind(cycle) == kind:
			return cycle
	check(false, "No visit of kind " + kind)
	return 1

func fight(ants: int, soldiers: int, kind: String, guard_room: bool = false) -> Colony:
	var c := colony(ants, soldiers)
	c.set_work_priority("foraging", 0)
	if guard_room:
		c.rooms = [{"kind": "GUARD_ROOM", "slot": 0, "parent": -1, "progress": 1.0}]
	for agent in c.agents:
		agent.expedition = true
		agent.phase = "combat"
		agent.travel = 1.0
	var cycle := 0 if kind == "spider" else find_visit(c, kind)
	arrive(c, cycle)
	while c.elapsed < c.encounter_start(cycle) + Colony.DANGER_WARNING + 32.0:
		c.elapsed += Colony.STEP
		c.tick_danger()
	return c

func test_schedule() -> void:
	var c := colony(3)
	c.encounter_seed = 71
	check(c.encounter_kind(0) == "spider" and c.encounter_start(0) == Colony.DANGER_START, "The first visit is not the familiar spider")
	var starts := {}
	var sides := {}
	for block in 6:
		var kinds: Array = []
		for cycle in range(1 + block * 4, 5 + block * 4):
			kinds.append(c.encounter_kind(cycle))
			var offset: float = c.encounter_start(cycle) - Colony.DANGER_START - cycle * Colony.DANGER_INTERVAL
			check(offset >= 0 and offset <= 30, "A visit left its time window")
			starts[offset] = true
			arrive(c, cycle)
			sides[c.enemy_position().x > 400] = true
		kinds.sort()
		check(kinds == (["beetle", "spider", "spider", "windfall"] if block == 0 and "hunter" not in kinds else ["beetle", "hunter", "spider", "windfall"]), "A set of visits lacks variety: " + str(kinds))
	for cycle in range(1, 4):
		check(c.encounter_kind(cycle) != "hunter", "A hunter came too early")
	check(starts.size() > 5 and sides.size() == 2, "Visits keep the same time or side")
	var other := colony(3)
	other.encounter_seed = 72
	check(range(1, 25).any(func(i): return other.encounter_kind(i) != c.encounter_kind(i)), "Every colony gets the same visits")

func test_warning_precedes_every_visit() -> void:
	var c := colony(3)
	for cycle in 25:
		c.elapsed = c.encounter_start(cycle) - Colony.STEP
		check(not c.encounter_warning() and not c.encounter_present(), "A visit began before its warning")
		c.elapsed = c.encounter_start(cycle)
		check(c.encounter_warning() and not c.encounter_present(), "A visit had no warning")
		c.elapsed += Colony.DANGER_WARNING - Colony.STEP
		check(c.encounter_warning() and not c.encounter_present(), "A warning was too short")
		c.elapsed += Colony.STEP
		check(c.encounter_present(), "A visit did not arrive")
		check(c.sheltering() == (c.encounter_kind() in ["spider", "hunter"]), "Ants shelter from the wrong visits")

func test_weak_teams_pay_and_strong_teams_do_not() -> void:
	# [ants, soldiers, kind, guard room, losses, victory]
	for row in [[3, 0, "spider", false, 1, true], [6, 0, "spider", false, 0, true], [3, 3, "spider", false, 0, true],
			[3, 0, "spider", true, 0, true], [6, 6, "hunter", false, 0, true], [6, 0, "hunter", false, 1, true],
			[3, 0, "hunter", false, 3, false], [3, 0, "beetle", false, 0, true]]:
		var c := fight(row[0], row[1], row[2], row[3])
		check(c.lost_workers == row[4], "%s: lost %d" % [str(row), c.lost_workers])
		check((c.enemy_health <= 0) == row[5], "%s: wrong outcome, health %.1f" % [str(row), c.enemy_health])

func test_forecast_matches_the_fight() -> void:
	var c := colony(6)
	c.elapsed = Colony.DANGER_START
	c.tick_danger()
	check(c.safe_strength() == 4, "Wrong safe strength for a spider: %d" % c.safe_strength())
	c.rooms = [{"kind": "GUARD_ROOM", "slot": 0, "parent": -1, "progress": 1.0}]
	check(c.safe_strength() == 3, "A Guard chamber did not help the forecast")
	c.agents[0].caste = "soldier"
	check(c.dispatch_expedition() and c.expedition_strength() == 4, "Team strength is wrong")

func test_rewards() -> void:
	var hunter := fight(6, 6, "hunter")
	check(hunter.fungus == 12 + Colony.HUNTER_FUNGUS and hunter.carcass_remaining == 18 and hunter.defeated_predators == 1, "A beaten hunter left the wrong reward")
	var beetle := fight(6, 0, "beetle")
	check(beetle.carcass_remaining == 0 and beetle.pending_carcasses.is_empty() and beetle.fungus == 12, "A beetle left a spider reward")

func test_beetle_eats_plants_until_engaged() -> void:
	var c := colony(0)
	var before := c.surface_food
	arrive(c, find_visit(c, "beetle"))
	for i in 40:
		c.elapsed += Colony.STEP
		c.tick_danger()
	check(is_equal_approx(before - c.surface_food, 10.0), "A beetle ate %.1f" % (before - c.surface_food))
	for site in c.surface_sites:
		site.remaining = 0.5 if int(site.id) == 0 else 0.0
	for i in 4:
		c.elapsed += Colony.STEP
		c.tick_danger()
	check(c.surface_food == 0 and c.surface_sites[0].regrow_clock == Colony.SITE_REGROW_DELAY, "An eaten plant does not recover")
	var away := colony(0)
	away.away_mode = true
	arrive(away, find_visit(away, "beetle"))
	for i in 40:
		away.elapsed += Colony.STEP
		away.tick_danger()
	check(is_equal_approx(away.surface_food, before), "A beetle ate while the player was away")

func test_windfall_fills_one_plant_once() -> void:
	var c := colony(0)
	for site in c.surface_sites:
		site.remaining = 0.0
		site.regrow_clock = 70.0
	c.elapsed = c.encounter_start(find_visit(c, "windfall")) + Colony.DANGER_WARNING - 1.0
	for i in 60:
		c.elapsed += Colony.STEP
		c.tick_danger()
	var filled := c.surface_sites.filter(func(site): return site.remaining > 0)
	check(filled.size() == 1 and c.surface_food == 12.0 and filled[0].regrow_clock == 0.0, "A windfall gave %.1f food" % c.surface_food)

func test_save_keeps_the_schedule() -> void:
	var c := colony(6)
	c.encounter_seed = 4242
	arrive(c, find_visit(c, "hunter"))
	c.tick_danger()
	c.enemy_health = 55.0
	check(c.save_game("user://encounters.json") == OK, "Could not save a visit")
	var loaded := Colony.new()
	check(loaded.load_game("user://encounters.json"), "Could not load a visit")
	check(loaded.enemy_health == 55.0 and range(30).all(func(i): return loaded.encounter_kind(i) == c.encounter_kind(i) and loaded.encounter_start(i) == c.encounter_start(i)), "Loading changed the visits")
	# A version-19 save in the middle of a visit keeps its familiar spider.
	var old := colony(6).snapshot(false)
	old.version = 19
	old.erase("encounter_seed")
	old.erase("encounter_from")
	old.elapsed = Colony.DANGER_START + 3 * Colony.DANGER_INTERVAL + 15.0
	old.enemy_cycle = 3
	old.enemy_health = 7.0
	old.attacked_cycle = -1
	var file := FileAccess.open("user://encounters19.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(old, "", true, true))
	file.close()
	check(loaded.load_game("user://encounters19.json"), "Version 19 no longer loads")
	check(loaded.danger_active() and loaded.encounter_kind() == "spider" and loaded.encounter_start(3) == 420.0 and loaded.enemy_health == 7.0, "Migration changed a visit in progress")
	check(loaded.encounter_from == 4 and range(4, 12).any(func(i): return loaded.encounter_kind(i) == "beetle"), "An old colony gets no new visits")
	for bad in [["encounter_seed", -1.0], ["encounter_seed", 0.5], ["encounter_from", -1.0], ["enemy_health", 61.0]]:
		var broken := c.snapshot(false)
		broken[bad[0]] = bad[1]
		file = FileAccess.open("user://encounters_bad.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(broken, "", true, true))
		file.close()
		check(not Colony.new().load_game("user://encounters_bad.json"), "Accepted an invalid " + bad[0])

func test_return_during_a_visit_is_harmless() -> void:
	var c := colony(3)
	for agent in c.agents:
		agent.expedition = true
		agent.phase = "combat"
		agent.travel = 1.0
	c.elapsed = 136.0
	c.tick_danger()
	c.finish_away_progress()
	for i in 50:
		c.elapsed += Colony.STEP
		c.tick_danger()
	check(c.lost_workers == 0, "A visit already running on return killed an ant")

func _initialize() -> void:
	test_schedule()
	test_warning_precedes_every_visit()
	test_weak_teams_pay_and_strong_teams_do_not()
	test_forecast_matches_the_fight()
	test_rewards()
	test_beetle_eats_plants_until_engaged()
	test_windfall_fills_one_plant_once()
	test_save_keeps_the_schedule()
	test_return_during_a_visit_is_harmless()
	if failures == 0:
		print("PASS: varied visits, fair warnings, spider strikes, forecasts, rewards, plants and saves")
	quit(0 if failures == 0 else 1)
