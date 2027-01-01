extends SceneTree

var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func colony(kinds: Array, adults: int) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.founding_progress = 1.0
	for kind in kinds:
		var slot := -1
		for candidate in MapLayout.SLOT_COUNT:
			if slot < 0 and c.plan_room(kind, candidate):
				slot = candidate
				c.room_at(candidate).progress = 1.0
		check(slot >= 0, "No legacy slot for %s" % kind)
	c.workers = adults
	c.sync_agents()
	c.food = 30.0
	return c

func eggs_laid(nurseries: int, seconds: float) -> int:
	var kinds: Array = ["LIVING_ROOM"]
	for i in nurseries:
		kinds.append("NURSERY_ROOM")
	var c := colony(kinds, 20)
	for i in 8:
		c.brood.append({"id": c.next_brood_id, "caste": "worker", "stage": 0, "age": 0.0})
		c.next_brood_id += 1
	var first := c.next_brood_id
	for i in int(seconds / Colony.STEP):
		c.food = 30.0
		c.tick()
	return c.next_brood_id - first

func test_staffed_nurseries_speed_up_the_queen() -> void:
	var none := eggs_laid(0, 90)
	var one := eggs_laid(1, 90)
	var three := eggs_laid(3, 90)
	check(none == 10, "The original laying rhythm changed: %d" % none)
	check(one >= none + 2, "One staffed Nursery did not help the queen: %d" % one)
	check(three >= one + 4, "Further Nurseries did not help the queen: %d" % three)
	check(three <= 22, "Laying exceeded its bound: %d" % three)
	var unattended := colony(["LIVING_ROOM", "NURSERY_ROOM"], 20)
	unattended.set_work_priority("nursing", 0)
	unattended.lay_clock = 0.0
	unattended.tick()
	check(is_equal_approx(unattended.lay_clock, Colony.STEP), "An unattended Nursery changed laying")

func busy_peak(kinds: Array, phase: String) -> Dictionary:
	var c := colony(kinds, 40)
	var peak := 0
	var slots: Dictionary = {}
	for i in 200:
		c.waste = 20.0
		c.raw_protein = 50.0
		c.food = 30.0
		c.tick()
		var now := 0
		for ant in c.agents:
			if ant.phase == phase:
				now += 1
				slots[int(ant.slot)] = true
		peak = maxi(peak, now)
	return {"peak": peak, "rooms": slots.size()}

func test_second_chambers_open_work_places() -> void:
	check(busy_peak(["PROCESSING_ROOM"], "processing").peak == 2, "One Processing chamber must keep two places")
	var two := busy_peak(["PROCESSING_ROOM", "PROCESSING_ROOM"], "processing")
	check(two.peak == 4 and two.rooms == 2, "A second Processing chamber stayed unused: %s" % two)
	check(busy_peak(["REFUSE_ROOM"], "cleaning").peak == 1, "One Refuse chamber must keep one place")
	var refuse := busy_peak(["REFUSE_ROOM", "REFUSE_ROOM"], "cleaning")
	check(refuse.peak == 2 and refuse.rooms == 2, "A second Refuse chamber stayed unused: %s" % refuse)

func test_cleaners_do_not_share_one_unit_of_waste() -> void:
	var c := colony(["REFUSE_ROOM", "REFUSE_ROOM"], 20)
	c.waste = 1.0
	c.tick()
	check(c.agents.filter(func(ant): return ant.phase == "cleaning").size() == 1, "Two cleaners claimed one unit of waste")

func unload(kinds: Array, food: float) -> Colony:
	var c := colony(kinds, 1)
	c.food = food
	c.set_work_priority("foraging", 0)
	var ant: Dictionary = c.agents[0]
	ant.phase = "deliver"
	ant.cargo = 2.0
	ant.forage_site = 0
	ant.slot = c.storage_slot()
	c.tick()
	return c

func test_food_store_keeps_more_of_each_load() -> void:
	var royal := unload([], 10.0)
	var store := unload(["PANTRY_ROOM"], 10.0)
	check(absf(store.food - royal.food - 0.5) < 0.001, "A store load must be worth 25%% more: %f vs %f" % [store.food, royal.food])
	check(store.agents[0].cargo == 0.0 and store.delivered >= 2.0, "The load did not leave its carrier")
	var full := unload(["PANTRY_ROOM"], 119.9)
	check(full.food <= full.food_capacity() + 0.0001, "The bonus overfilled the store")
	# Removing a store leaves surplus food that an arriving load must not erase.
	var surplus := unload([], 55.0)
	check(surplus.food > 54.9 and surplus.agents[0].cargo == 2.0, "Unloading erased surplus food")

func bare(adults: int = 30) -> Colony:
	var c := colony(["LIVING_ROOM"], adults)
	c.food = 39.9
	for site in c.surface_sites:
		site.remaining = 0.0
		site.regrow_clock = 0.0 if int(site.id) == Colony.RAIN_SEED_SITE_ID else Colony.SITE_REGROW_DELAY
	return c

func carers(c: Colony) -> int:
	return c.agents.filter(func(ant): return ant.cargo_kind == "care" and ant.phase in ["outbound", "collect"]).size()

func test_idle_ants_help_plants_recover() -> void:
	var tended := bare()
	var alone := bare()
	alone.set_work_priority("foraging", 0)
	var peak := 0
	for i in int(50.0 / Colony.STEP):
		tended.tick()
		alone.tick()
		peak = maxi(peak, carers(tended))
		for ant in tended.agents:
			check(ant.cargo_kind != "care" or ant.cargo == 0.0, "A plant carer conjured cargo")
		if failures > 0:
			break
	check(peak > 0, "No idle ant tended an empty plant")
	check(carers(alone) == 0, "Foraging Off still sent plant carers")
	check(tended.surface_food > 0.0 or tended.delivered > 0.0, "Tending did not bring a harvest forward")
	check(alone.surface_food == 0.0, "An untended plant recovered early")

func test_plant_care_respects_rest_and_shelter() -> void:
	var resting := bare()
	for site in resting.surface_sites:
		resting.set_surface_priority(int(site.id), 0)
	for i in 40:
		resting.tick()
	check(carers(resting) == 0, "Rest must keep ants away from a plant")
	var hunted := bare()
	hunted.elapsed = Colony.DANGER_START + 1.0
	for i in 20:
		hunted.tick()
	check(hunted.sheltering() and carers(hunted) == 0, "Carers ignored the spider warning")

func test_plant_carers_survive_a_save() -> void:
	var c := bare()
	for i in 12:
		c.tick()
	check(carers(c) > 0, "No carer was travelling to save")
	var path := "user://chamber_roles.json"
	check(c.save_game(path) == OK, "Saving plant carers failed")
	var loaded := Colony.new()
	check(loaded.load_game(path), "A colony with plant carers could not be loaded")
	for i in 120:
		c.tick()
		loaded.tick()
	check(JSON.stringify(c.snapshot()) == JSON.stringify(loaded.snapshot()), "Plant care diverged after loading")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	old.version = 18
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(old))
	check(not Colony.new().load_game(path), "Format 18 cannot contain plant carers")

func test_hunger_outranks_plant_care() -> void:
	var c := bare(6)
	for i in 4:
		c.agents[i].phase = "outbound"
		c.agents[i].cargo_kind = "care"
		c.agents[i].forage_site = 1
	c.food = 2.5
	c.surface_site_at(0).remaining = 12.0
	c.set_work_priority("guarding", 2)
	c.tick()
	check(c.agents.any(func(ant): return ant.cargo_kind == "plant" and ant.phase == "outbound"), "Plant carers used up the urgent foraging places")

func test_each_nursery_gets_its_own_carer() -> void:
	var c := colony(["NURSERY_ROOM", "NURSERY_ROOM", "NURSERY_ROOM", "LIVING_ROOM"], 30)
	for i in 12:
		c.brood.append({"id": i + 1, "caste": "worker", "stage": 0, "age": 0.0})
	c.next_brood_id = 13
	# Two carers already crowd one chamber, as they can after a new one opens.
	for i in 3:
		c.agents[i].phase = "nursing"
		c.agents[i].slot = int(c.rooms[i % 2].slot)
		c.agents[i].timer = 2.0
	for i in 160:
		for item in c.brood:
			item.age = 0.0
		c.food = 30.0
		c.tick()
	check(c.staffed_nurseries() == 3, "Carers crowded together: %d" % c.staffed_nurseries())
	var sparse := colony(["REARING_ROOM", "NURSERY_ROOM", "NURSERY_ROOM"], 30)
	sparse.brood = [{"id": 1, "caste": "worker", "stage": 0, "age": 0.0}]
	sparse.next_brood_id = 2
	sparse.tick()
	check(sparse.role_counts().nursing == 1, "Several carers crowded around one egg")

func test_plant_care_keeps_a_reserve() -> void:
	for adults in [6, 20]:
		var c := bare(adults)
		c.set_work_priority("nursing", 0)
		var fewest: int = adults
		for i in 60:
			c.tick()
			fewest = mini(fewest, c.agents.filter(func(ant): return ant.phase == "idle").size())
		check(fewest >= 3, "Plant care left only %d of %d ants free" % [fewest, adults])

func test_store_bonus_reserves_its_space() -> void:
	var c := colony(["PANTRY_ROOM"], 1)
	c.agents[0].phase = "return"
	c.agents[0].cargo = 2.0
	c.agents[0].slot = c.storage_slot()
	check(is_equal_approx(c._incoming_plant_food(), 2.5), "The store bonus has no reserved space")

func test_foraging_off_recalls_reserved_carers() -> void:
	var c := colony(["PANTRY_ROOM"], 1)
	c.set_assignment_mode(true)
	var ant: Dictionary = c.agents[0]
	check(c.assign_agent_to_room(int(ant.id), c.storage_slot()), "Could not reserve a supplier")
	ant.phase = "outbound"
	ant.cargo_kind = "care"
	ant.forage_site = 1
	ant.slot = c.storage_slot()
	c.set_work_priority("foraging", 0)
	c.tick()
	check(ant.phase not in ["outbound", "collect"], "A reserved carer ignored Foraging Off")

func _initialize() -> void:
	test_staffed_nurseries_speed_up_the_queen()
	test_second_chambers_open_work_places()
	test_cleaners_do_not_share_one_unit_of_waste()
	test_food_store_keeps_more_of_each_load()
	test_idle_ants_help_plants_recover()
	test_plant_care_respects_rest_and_shelter()
	test_plant_carers_survive_a_save()
	test_hunger_outranks_plant_care()
	test_each_nursery_gets_its_own_carer()
	test_store_bonus_reserves_its_space()
	test_foraging_off_recalls_reserved_carers()
	test_plant_care_keeps_a_reserve()
	if failures == 0:
		print("PASS: nurseries, work places, food stores and plant care")
	quit(1 if failures > 0 else 0)
