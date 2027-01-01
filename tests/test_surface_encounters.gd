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

func test_visitors_leave_rain_seeds_to_the_rain_cycle() -> void:
	var c := colony(0)
	var rain_seeds := c.surface_site_at(Colony.RAIN_SEED_SITE_ID)
	arrive(c, find_visit(c, "windfall"))
	c.tick_danger()
	check(rain_seeds.remaining == 0.0, "Windfall created a rain seed patch")
	rain_seeds.remaining = 2.0
	c._beetle_eats(Colony.RAIN_SEED_POSITION)
	check(rain_seeds.remaining == 2.0 and rain_seeds.regrow_clock == 0.0, "A beetle disturbed the temporary rain seeds")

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

func test_migrated_colony_meets_hunters_late() -> void:
	for seed_value in 40:
		var c := colony(3)
		c.encounter_seed = seed_value
		c.encounter_from = 30
		for cycle in range(30, 33):
			check(c.encounter_kind(cycle) != "hunter", "A migrated colony met a hunter on varied visit %d" % (cycle - 29))

# A full team stands at the plant while the spider is in reach.
func engaged(ants: int, soldiers: int = 0) -> Colony:
	var c := colony(ants, soldiers)
	c.set_work_priority("foraging", 0)
	for agent in c.agents:
		agent.expedition = true
		agent.phase = "combat"
		agent.travel = 1.0
	c._update_expedition_size()
	c.elapsed = 135.0
	c.tick_danger()
	return c

func test_forecast_follows_the_running_fight() -> void:
	# For every remaining time, the forecast is exactly the weakest safe team.
	for guard_room in [false, true]:
		for kind in ["spider", "hunter"]:
			for waited in 14:
				var safe := 0
				for strength in range(1, 200):
					var c := engaged(1)
					if guard_room:
						c.rooms = [{"kind": "GUARD_ROOM", "slot": 0, "parent": -1, "progress": 1.0}]
					if kind == "hunter":
						arrive(c, find_visit(c, "hunter"))
						while not c.is_fighting(c.agents[0]):
							c.elapsed += Colony.STEP
						c.enemy_cycle = c.danger_cycle()
					c.enemy_health = 20.0
					c.contact_time = waited * Colony.STEP
					safe = c.safe_strength()
					# One loss at the strike proves the team was too weak.
					while c.agents.size() < strength:
						var extra: Dictionary = c.agents[0].duplicate()
						extra.id = c.agents.size() + 1
						c.agents.append(extra)
					c.workers = strength
					while c.enemy_health > 0 and c.lost_workers == 0:
						c.tick_danger()
					check((c.lost_workers == 0) == (strength >= safe), "%s after %d steps, guard %s: %d ants, forecast %d" % [kind, waited, guard_room, strength, safe])
					if strength > safe:
						break
	var late := engaged(6)
	for i in range(3, 6):
		late.agents[i].phase = "outbound"
		late.agents[i].travel = 0.0
	check(late.expedition_status() == "fighting" and late.expedition_strength() == 3, "Ants still on the way count as fighting")
	late.elapsed = Colony.DANGER_START
	check(late.expedition_strength() == 6, "The forecast before a fight misses part of the team")

func run_danger(c: Colony, seconds: float) -> void:
	for i in int(seconds / Colony.STEP):
		c.elapsed += Colony.STEP
		c.tick_danger()

func test_missed_visit_gives_no_free_victory() -> void:
	var c := engaged(6)
	c.enemy_health = 24.0
	c.finish_away_progress(119.0)
	run_danger(c, 10)
	check(c.lost_workers == 0 and c.enemy_health == 24.0 and c.defeated_predators == 0 and c.carcass_remaining == 0, "A harmless visit gave a free victory")
	check(c.expedition_status() == "guarding" and c.attacked_cycle == -1, "A harmless visit looks like a fight")
	# The next visit, whose warning is visible, is dangerous again.
	c.encounter_from = 30
	arrive(c, 1)
	run_danger(c, 10)
	check(c.defeated_predators == 1, "The visit after a harmless one is harmless too")
	var beetle := colony(0)
	arrive(beetle, find_visit(beetle, "beetle"))
	var before := beetle.surface_food
	beetle.finish_away_progress(beetle.encounter_start(beetle.danger_cycle()) - 1.0)
	run_danger(beetle, 10)
	check(beetle.surface_food == before, "A beetle of a missed visit ate plants")

func test_short_absence_keeps_the_danger() -> void:
	# Leaving after the warning appeared does not make the spider harmless.
	for left_at in [Colony.DANGER_START, 134.0]:
		var c := engaged(3)
		c.finish_away_progress(left_at)
		check(c.harmless_cycle == -1, "An absence after the warning made the visit harmless")
	var short := engaged(3)
	OfflineProgress.stamp(short, 1000, false)
	OfflineProgress.apply(short, 1000.25)
	check(short.harmless_cycle == -1, "Reloading during a fight disarmed the spider")
	run_danger(short, 4)
	check(short.lost_workers == 1, "Reloading during a fight saved a weak team")
	# Returning inside a warning that started while away is a missed warning.
	var warned := colony(3)
	warned.elapsed = Colony.DANGER_START - 1.0
	OfflineProgress.stamp(warned, 1000, false)
	OfflineProgress.apply(warned, 1000.0 + 4.0 / Colony.BASE_TEMPO)
	check(warned.danger_warning() and warned.harmless_cycle == 0, "A warning that started while away still threatens ants")
	# A second short absence must not bring the danger back.
	OfflineProgress.apply(warned, 1000.0 + 5.0 / Colony.BASE_TEMPO)
	check(warned.harmless_cycle == 0, "A second absence re-armed the visit")

func test_exposed_worker_loss_does_not_protect_a_team() -> void:
	var c := engaged(3)
	c.contact_time = 0.0
	c.attacked_cycle = 0
	run_danger(c, 4)
	check(c.lost_workers == 1, "An earlier worker loss protected the expedition")
	# A travelling expedition is not an ordinary worker either.
	for expedition in [false, true]:
		var walker := colony(3)
		walker.elapsed = 137.0
		walker.tick_danger()
		for agent in walker.agents:
			agent.forage_site = -1 if expedition else 0
			agent.phase = "outbound"
			agent.travel = 1.0
			agent.expedition = expedition
		for i in 28:
			walker.tick_danger()
		check(walker.lost_workers == (2 if expedition else 1), "Expedition %s: %d exposed ants lost" % [expedition, walker.lost_workers])
		check(walker.attacked_cycle == (-1 if expedition else 0), "The wrong loss used up the worker limit")

func test_retreat_before_the_strike_saves_everyone() -> void:
	var c := engaged(3)
	while c.contact_time < Colony.CONTACT_GRACE - Colony.STEP:
		c.advance(Colony.STEP)
	check(c.lost_workers == 0, "The strike came early")
	c.retreat_expedition()
	check(c.contact_time == 0.0, "A retreat kept the strike running")
	c.advance(30)
	check(c.lost_workers == 0, "A retreat in time still lost an ant")

func test_late_forager_does_not_delay_regrowth() -> void:
	var c := colony(1)
	c.surface_sites[0].remaining = 0.0
	c.surface_sites[0].regrow_clock = 20.0
	c.agents[0].phase = "collect"
	c.agents[0].travel = 1.0
	c.agents[0].timer = 0.0
	c.agents[0].forage_site = 0
	c.tick_workers()
	check(c.agents[0].phase == "return" and c.surface_sites[0].regrow_clock < 20.0, "An empty trip restarted the plant's recovery")

func test_harmless_visit_is_saved() -> void:
	var c := engaged(3)
	c.finish_away_progress(119.0)
	check(c.save_game("user://harmless.json") == OK, "Could not save a harmless visit")
	var loaded := Colony.new()
	check(loaded.load_game("user://harmless.json") and loaded.harmless_cycle == 0, "Loading re-armed a harmless visit")
	for bad in [-2.0, 0.5, 1.0, "0"]:
		var broken := c.snapshot(false)
		broken.harmless_cycle = bad
		write_json(broken)
		check(not Colony.new().load_game("user://harmless_bad.json"), "Accepted harmless_cycle " + str(bad))
	var old := c.snapshot(false)
	old.version = 19
	for key in ["encounter_seed", "encounter_from", "harmless_cycle"]:
		old.erase(key)
	write_json(old)
	check(loaded.load_game("user://harmless_bad.json") and loaded.harmless_cycle == -1, "Version 19 did not migrate harmless_cycle")

func write_json(data: Dictionary) -> void:
	var file := FileAccess.open("user://harmless_bad.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()

func test_short_absence_keeps_the_strike_clock() -> void:
	var c := colony(3)
	c.set_work_priority("foraging", 0)
	c.elapsed = 138.0
	c.tick_danger()
	c.contact_time = 2.0
	OfflineProgress.stamp(c, 1000.0, false)
	OfflineProgress.apply(c, 1001.0)
	check(c.danger_active() and c.contact_time == 2.0, "Reloading reset the spider's next strike")

func test_harmless_visit_lets_ants_work() -> void:
	var c := colony(3)
	c.elapsed = 136.0
	c.finish_away_progress()
	check(c.danger_active() and c.visit_is_harmless() and not c.sheltering(), "Ants hide from a visitor that cannot hurt them")
	c.elapsed = c.encounter_start(1)
	check(not c.visit_is_harmless(), "A later visit stayed harmless")

func _initialize() -> void:
	test_harmless_visit_lets_ants_work()
	test_short_absence_keeps_the_strike_clock()
	test_schedule()
	test_warning_precedes_every_visit()
	test_weak_teams_pay_and_strong_teams_do_not()
	test_forecast_matches_the_fight()
	test_rewards()
	test_beetle_eats_plants_until_engaged()
	test_windfall_fills_one_plant_once()
	test_visitors_leave_rain_seeds_to_the_rain_cycle()
	test_save_keeps_the_schedule()
	test_return_during_a_visit_is_harmless()
	test_migrated_colony_meets_hunters_late()
	test_forecast_follows_the_running_fight()
	test_missed_visit_gives_no_free_victory()
	test_short_absence_keeps_the_danger()
	test_exposed_worker_loss_does_not_protect_a_team()
	test_retreat_before_the_strike_saves_everyone()
	test_late_forager_does_not_delay_regrowth()
	test_harmless_visit_is_saved()
	if failures == 0:
		print("PASS: varied visits, fair warnings, spider strikes, forecasts, rewards, plants and saves")
	quit(0 if failures == 0 else 1)
