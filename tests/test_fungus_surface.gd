extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func fixture(count: int = 4) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.food = 35
	c.workers = count
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role,0)
	return c
func persisted(c: Colony) -> void:
	check(c.save_game("user://economy.json") == OK,"Save failed")
	var restored := Colony.new()
	check(restored.load_game("user://economy.json"),"Economy/foraging save could not reload")
	check(restored.fungus == c.fungus and is_equal_approx(restored.surface_food,c.surface_food),"Wallet or total surface stock changed on reload")
func check_typed_food() -> void:
	var c := fixture(4)
	c.food = 10.0
	c.set_work_priority("foraging", 1)
	assert(c.plan_room("PANTRY_ROOM", 0))
	c.room_at(0).progress = 1.0
	c.refresh_topology()
	var selected := [0, 1, 2, 5]
	for i in selected.size():
		var agent: Dictionary = c.agents[i]
		agent.phase = "outbound"
		agent.forage_site = selected[i]
		agent.travel = 0.92
		agent.slot = 0
	var motion := AntMotion.new()
	var cargo_seen := {}
	var received := {}
	var step := 1.0 / 30.0
	for frame in 1440:
		if frame % 8 == 0:
			c.tick_workers()
		motion.update(c, c.agents, frame * step, step)
		for i in selected.size():
			var agent: Dictionary = c.agents[i]
			var kind: String = Colony.PLANT_FOOD_KINDS[i]
			if agent.forage_site == selected[i] and agent.phase == "return" and motion.poses[agent.id].cargo:
				check(motion.poses[agent.id].cargo_style == kind,"The carried sprite does not match the food source")
				cargo_seen[kind] = true
			if c.plant_food.has(kind) and not received.has(kind):
				check(cargo_seen.has(kind),"The pantry showed food before it was visibly carried")
				check(Vector2(motion.poses[agent.id].position).distance_to(c.worker_route_position(agent, 0.0)) < 18.0,"Food was stored before the carrier reached the pantry")
				received[kind] = true
		if c.plant_food.size() == selected.size():
			break
	check(cargo_seen.size() == 4 and c.plant_food.size() == 4,"Not every plant food kept its identity from pickup to pantry")
	var old_berries := float(c.plant_food.get("berry", 0.0))
	var eaten := c.food * 0.25
	c._consume_food(eaten)
	check(is_equal_approx(float(c.plant_food.get("berry", 0.0)), old_berries * 0.75),"Consuming food left phantom berries in storage")
	var restored := ColonyBackup.decode(ColonyBackup.encode(c, true, 0.0))
	check(restored.ok,"Typed food and ongoing trips failed to restore")
	if restored.ok:
		for kind in c.plant_food:
			check(is_equal_approx(float(restored.candidate.plant_food[kind]), float(c.plant_food[kind])),"Saving changed a pantry food amount")
	var corrupt := c.snapshot()
	corrupt.plant_food.berry = 100.0
	var path := "user://pantry-validation.json"
	assert(Colony.write_snapshot_file(path, JSON.stringify(corrupt)) == OK)
	check(not Colony.new().load_game(path),"A save added more berries than the whole food inventory")
	corrupt.erase("plant_food")
	corrupt.version = 22
	assert(Colony.write_snapshot_file(path, JSON.stringify(corrupt)) == OK)
	var old := Colony.new()
	check(old.load_game(path) and is_equal_approx(old.plant_food_stocks().seed, c.food),"An older save lost its untyped supplies")
	var atlas := preload("res://assets/generated/forage_food.png").get_image()
	var silhouettes := []
	for i in 4:
		var mask := atlas.get_region(Rect2i(i % 2 * 16, i / 2 * 16, 16, 16))
		var opaque := PackedByteArray()
		for row in 16:
			for column in 16:
				opaque.append(1 if mask.get_pixel(column, row).a > 0 else 0)
		check(opaque.count(1) > 20 and opaque not in silhouettes,"A food sprite is missing or reuses another food's shape")
		silhouettes.append(opaque)
func farm_batch_ticks(point: Vector2, reload: bool) -> int:
	var colony := fixture(1)
	colony.food = 20.0
	colony.plant_food = {"leaf": 10.0, "berry": 10.0}
	var slot := colony.plan_room_at("FUNGUS_FARM", point)
	check(slot >= 0, "Farm test could not place a room at " + str(point))
	if slot < 0:
		return -1
	colony.room_at(slot).progress = 1.0
	colony.set_assignment_mode(true)
	check(colony.assign_agent_to_room(1, slot), "Farm test could not assign a gardener")
	for tick in 200:
		colony.tick_workers()
		if colony.agents[0].farming_input == 2.0:
			break
	check(colony.agents[0].farming_input == 2.0 and colony.agents[0].task_delay == 0.0, "Gardener did not reserve a batch on arrival")
	if reload:
		var timer: float = colony.agents[0].timer
		var result := ColonyBackup.decode(ColonyBackup.encode(colony, true, 0.0))
		check(result.ok, "Damp farm batch could not reload")
		if not result.ok:
			return -1
		colony = result.candidate
		check(is_equal_approx(colony.agents[0].timer, timer), "Reload changed damp farm batch progress")
	var harvests := colony.fungus_harvested
	var wallet := colony.fungus
	for tick in range(2, 41):
		colony.tick_workers()
		if colony.fungus_harvested > harvests:
			check(colony.fungus_harvested == harvests + 1 and colony.fungus == wallet + 1,
				"One farm batch did not produce exactly one fungus")
			check(is_equal_approx(colony.food, 18.0) and is_equal_approx(colony.plant_food.leaf, 9.0)
				and is_equal_approx(colony.plant_food.berry, 9.0), "Farm location changed the two-food typed ingredient cost")
			return tick
	check(false, "Farm batch did not finish")
	return -1

func rain_foragers(count: int) -> Colony:
	var colony := fixture(count)
	colony.food = 18.0
	for site in colony.surface_sites:
		if int(site.id) != Colony.RAIN_SEED_SITE_ID:
			colony.set_surface_priority(int(site.id), 0)
	return colony

func check_rain_after_shelter() -> void:
	var colony := fixture(8)
	colony.encounter_from = 2
	colony.food = 16.0
	colony.set_work_priority("foraging", 1)
	colony.elapsed = Colony.RAIN_START + Colony.RAIN_SEED_START_AGE - Colony.STEP
	colony.advance(Colony.STEP)
	check(colony.sheltering(), "First rain fixture did not overlap the spider warning")
	colony.set_surface_priority(Colony.RAIN_SEED_SITE_ID, 2)
	while colony.rain_seed_time_remaining() > 0.0:
		colony.advance(Colony.STEP)
		if colony.agents.any(func(agent): return int(agent.forage_site) == Colony.RAIN_SEED_SITE_ID and agent.cargo > 0.0):
			check(not colony.sheltering(), "Rain seeds bypassed predator safety")
			return
	check(false, "First rain seeds expired before sheltered workers could collect them")

func check_rain_seeds() -> void:
	var colony := rain_foragers(8)
	var site_id := Colony.RAIN_SEED_SITE_ID
	var rain_end := Colony.RAIN_START + Colony.RAIN_WARNING + Colony.RAIN_DURATION
	var legacy := colony.snapshot(false)
	legacy.version = 21
	legacy.surface_sites = legacy.surface_sites.filter(func(site): return int(site.id) != site_id)
	var migrated := ColonyBackup.decode(JSON.stringify(legacy))
	check(migrated.ok, "Version 21 surface sites could not migrate")
	if migrated.ok:
		check(not migrated.candidate.surface_site_visible(site_id) and migrated.candidate.surface_priority(site_id) == 1,
			"Migration did not create an initially hidden Normal rain site")

	colony.elapsed = rain_end - 2.0 * Colony.STEP
	colony.advance(Colony.STEP)
	check(colony.rain_active() and not colony.surface_site_visible(site_id) and colony.rain_seed_time_remaining() == 0.0,
		"Rain seeds appeared before rain stopped")
	colony.advance(Colony.STEP)
	var site := colony.surface_site_at(site_id)
	check(colony.surface_site_visible(site_id) and site.remaining == Colony.RAIN_SEED_AMOUNT
		and is_equal_approx(colony.rain_seed_time_remaining(), Colony.RAIN_SEED_DURATION), "Rain did not expose a full temporary cache")
	colony.set_surface_priority(site_id, 2)
	colony.away_mode = true
	colony.set_work_priority("foraging", 1)
	var assigned := false
	for tick in 160:
		colony.advance(Colony.STEP)
		assigned = assigned or colony.agents.any(func(agent): return agent.phase == "outbound" and int(agent.forage_site) == site_id)
		if site.remaining <= 0.0:
			break
	check(assigned and site.remaining == 0.0 and colony.rain_seed_time_remaining() > 0.0, "Foragers did not exhaust the finite rain patch while it was open")
	var saved := ColonyBackup.decode(ColonyBackup.encode(colony, true, 0.0))
	check(saved.ok, "Depleted rain patch could not reload")
	if not saved.ok:
		return
	colony = saved.candidate
	check(colony.surface_priority(site_id) == 2 and colony.surface_site_at(site_id).remaining == 0.0,
		"Reload restored depleted seeds or discarded Priority")
	colony.advance(Colony.STEP)
	check(colony.rain_seed_time_remaining() > 0.0 and colony.surface_site_at(site_id).remaining == 0.0,
		"The rain patch regrew within the same cycle")
	var next_rain_end := rain_end + Colony.RAIN_INTERVAL
	colony.advance(next_rain_end - colony.elapsed - Colony.STEP)
	check(not colony.surface_site_visible(site_id) and colony.surface_site_at(site_id).remaining == 0.0,
		"The rain patch regrew between rain cycles")
	colony.advance(Colony.STEP)
	check(colony.surface_site_visible(site_id) and colony.surface_site_at(site_id).remaining == Colony.RAIN_SEED_AMOUNT
		and colony.surface_priority(site_id) == 2, "The next rain did not restore the finite cache with its saved Priority")

func check_rain_expiry_returns() -> void:
	var colony := rain_foragers(2)
	var site_id := Colony.RAIN_SEED_SITE_ID
	var rain_end := Colony.RAIN_START + Colony.RAIN_WARNING + Colony.RAIN_DURATION
	colony.elapsed = rain_end - Colony.STEP
	colony.advance(Colony.STEP)
	colony.away_mode = true
	colony.set_work_priority("foraging", 1)
	for tick in 100:
		colony.advance(Colony.STEP)
		if colony.agents[0].cargo > 0.0:
			break
	var loaded: Dictionary = colony.agents[0]
	var empty: Dictionary = colony.agents[1]
	check(loaded.phase == "return" and int(loaded.forage_site) == site_id and loaded.cargo > 0.0
		and empty.phase in ["outbound", "collect"] and int(empty.forage_site) == site_id,
		"Could not observe loaded and unladen workers on the rain route")
	colony.set_surface_priority(site_id, 0)
	var cargo := float(loaded.cargo)
	colony.elapsed = rain_end + Colony.RAIN_SEED_DURATION - Colony.STEP
	colony.advance(Colony.STEP)
	check(not colony.surface_site_visible(site_id) and colony.surface_site_at(site_id).remaining == 0.0,
		"Uncollected seeds survived the expiry")
	check(empty.phase == "return" and empty.cargo == 0.0 and loaded.phase == "return" and loaded.cargo == cargo,
		"Expiry did not recall the unladen worker or changed the existing seed load")
	var saved := ColonyBackup.decode(ColonyBackup.encode(colony, true, 0.0))
	check(saved.ok, "A loaded return from an expired rain patch could not reload")
	if not saved.ok:
		return
	colony = saved.candidate
	check(colony.surface_priority(site_id) == 0 and colony.carried_plant_kind(colony.agents[0]) == "seed",
		"Reload changed the expired site's Rest policy or the carried seed kind")
	for tick in 100:
		colony.advance(Colony.STEP)
		if colony.delivered > 0.0:
			break
	check(is_equal_approx(colony.delivered, cargo) and colony.plant_food.get("seed", 0.0) > 0.0,
		"The loaded worker did not finish the exact typed seed delivery after expiry")
	colony.advance(rain_end + Colony.RAIN_INTERVAL - colony.elapsed + 4.0)
	check(colony.surface_site_at(site_id).remaining == Colony.RAIN_SEED_AMOUNT and colony.surface_priority(site_id) == 0
		and not colony.agents.any(func(agent): return agent.phase in ["outbound", "collect"]),
		"Rest did not prevent departures when the next rain exposed fresh seeds")

func _initialize() -> void:
	check_typed_food()
	check_rain_after_shelter()
	check_rain_seeds()
	check_rain_expiry_returns()
	var normal_ticks := farm_batch_ticks(Vector2(-140, 620), false)
	var damp_ticks := farm_batch_ticks(MapLayout.DAMP_SOIL_CENTER, true)
	check(normal_ticks == 32 and damp_ticks == ceili(float(normal_ticks) / Colony.DAMP_FARM_SPEED) and damp_ticks < normal_ticks,
		"Damp soil did not speed up only the farm batch")
	var c := fixture()
	c.plant_food = {"leaf": 5.0, "fruit": 5.0}
	var start := c.fungus
	var point := Vector2(-140,620)
	check(c.placement_error("NURSERY_ROOM",point) == "" and c.fungus == start,"Preview spent currency")
	var slot := c.plan_room_at("NURSERY_ROOM",point)
	check(slot >= 12 and c.fungus == start-2,"Room did not charge exactly once")
	check(c.plan_room_at("NURSERY_ROOM",point) == -1 and c.fungus == start-2,"Invalid plan spent fungus")
	check(c.request_removal(slot) and c.fungus == start,"Untouched plan did not refund")
	c.fungus = 0
	check(c.placement_error("NURSERY_ROOM",point) == "fungus","Unfunded paid chamber allowed")
	var farm := c.plan_room_at("FUNGUS_FARM",point)
	check(farm >= 12 and c.fungus == 0,"An empty wallet cannot recover with a free farm")
	c.room_at(farm).progress = 1
	c.set_assignment_mode(true)
	check(c.assign_agent_to_room(1,farm),"Could not assign gardener")
	var food_start := c.food
	var arrived := false
	for i in 200:
		c.tick_workers()
		if c.agents[0].phase == "farming" and c.agents[0].farming_input > 0:
			arrived = true
			check(c.agents[0].task_delay == 0,"Farm consumed food before physical arrival")
			check(c.assignment_reason(c.agents[0]) == "manual_room","Gardener explanation lost its manual assignment")
			persisted(c)
			break
	check(arrived,"Gardener never arrived and reserved plant food")
	for i in 40:
		c.tick_workers()
		if c.fungus > 0:
			break
	check(c.fungus == 1 and is_equal_approx(food_start-c.food,2),"Fungus was created without its exact plant input")
	persisted(c)
	# Removing an unfinished batch refunds its actual reserved material.
	for i in 100:
		c.tick_workers()
		if c.agents[0].get("farming_input",0) == 2:
			break
	var before := c.food
	var before_fruit := float(c.plant_food.fruit)
	var reserved_fruit := float(c.agents[0].farming_food.fruit)
	check(c.request_removal(farm),"Could not remove farm")
	check(is_equal_approx(c.food,before+2) and c.agents[0].farming_input == 0,"Farm removal lost or duplicated reserved input")
	check(is_equal_approx(float(c.plant_food.fruit), before_fruit + reserved_fruit),"Farm removal lost the reserved food's kind")
	var f := fixture(12)
	f.food = 10
	f.set_work_priority("foraging",2)
	var destinations: Dictionary = {}
	var seen_cargo := false
	for i in 64:
		f.tick_workers()
		for ant in f.agents:
			if ant.phase in ["outbound","collect"]:
				destinations[int(ant.forage_site)] = true
	check(destinations.size() >= 3,"Surface foragers still all target one point")
	var g := fixture(1)
	g.food = 10
	g.set_work_priority("foraging",1)
	g.tick_workers()
	var ant: Dictionary = g.agents[0]
	var pickup: Dictionary = g.surface_site_at(int(ant.forage_site))
	var remaining := float(pickup.remaining)
	ant.phase = "collect"
	ant.timer = 0
	g.tick_workers()
	check(is_equal_approx(remaining-float(pickup.remaining),float(ant.cargo)),"Pickup amount did not disappear at its exact source")
	seen_cargo = float(ant.cargo) > 0
	check(seen_cargo,"No real surface cargo was collected")
	persisted(f)
	# An empty source stays empty until its discrete recovery; no hidden drip.
	var site: Dictionary = f.surface_sites[1]
	site.remaining = 0
	site.regrow_clock = Colony.SITE_REGROW_DELAY
	for i in 40:
		f._tick_surface_sites()
	check(site.remaining == 0 and site.regrow_clock == 65,"Empty source regenerated invisibly during the cooldown")
	for i in 260:
		f._tick_surface_sites()
	check(site.remaining == Colony.SITE_REGROW_AMOUNT and site.regrow_clock == 0,"Source did not recover its bounded visible harvest")
	var partial := fixture(1)
	var paid_room := partial.plan_room_at("NURSERY_ROOM",Vector2(-140,620))
	partial.room_at(paid_room).progress = 0.5
	check(partial.request_removal(paid_room) and partial.fungus == 11,"Partial cancellation did not return its unused integer cost")
	check(not partial.request_removal(paid_room) and partial.fungus == 11,"A cancelled chamber refunded twice")
	var finished := fixture(1)
	var post := finished.plan_room_at("GUARD_ROOM",Vector2(-140,620))
	finished.room_at(post).progress = 1
	check(finished.request_removal(post) and finished.fungus == 9,"Completed chamber created a currency refund")
	var routes := fixture(6)
	var motion := AntMotion.new()
	motion.update(routes,routes.agents,0,0)
	for id in 6:
		var trip: Dictionary = routes.agents[id].duplicate()
		trip.phase = "outbound"
		trip.forage_site = id
		for fraction in [0.0,0.25,0.5,0.75,1.0]:
			trip.travel = fraction
			var goal := motion._goal(routes,trip,0)
			check(motion.point(goal.branch,goal.distance).distance_to(routes.worker_route_position(trip,fraction)) < 0.01,"Surface display follows a different source route than the simulation")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://economy.json"))
	data.fungus = -1
	var file := FileAccess.open("user://bad_economy.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(data));file.close()
	var state := f.snapshot()
	check(not f.load_game("user://bad_economy.json") and f.snapshot() == state,"Corrupt wallet mutated the live colony")
	# A real v13-shaped trip keeps its stock and physical route during migration.
	var old := fixture(1)
	old.surface_food = 19
	old.agents[0].phase = "outbound"
	old.agents[0].forage_site = 0
	old.agents[0].travel = 0.37
	var expected_position := old.worker_route_position(old.agents[0],0.37)
	var legacy := old.snapshot()
	legacy.version = 13
	legacy.erase("fungus")
	legacy.erase("surface_sites")
	for agent in legacy.agents:
		agent.erase("forage_site")
		agent.erase("farming_input")
	for room in legacy.rooms:
		room.erase("fungus_paid")
	file = FileAccess.open("user://legacy_economy.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy));file.close()
	var migrated := Colony.new()
	check(migrated.load_game("user://legacy_economy.json"),"v13 colony failed to migrate")
	check(migrated.fungus == 12 and migrated.surface_food == 19 and migrated.surface_sites[0].remaining == 19,"Migration lost legacy surface stock or starter currency")
	check(migrated.agents[0].forage_site == 0 and migrated.worker_route_position(migrated.agents[0],0.37).distance_to(expected_position) < 0.01,"Migration moved an active surface forager")
	for id in range(1,6):
		check(migrated.surface_sites[id].remaining == 0 and migrated.surface_sites[id].regrow_clock == Colony.SITE_REGROW_DELAY,"Migration created unearned food at a new source")
	if failures == 0:
		print("PASS: funded chamber plans and refunds, fungus farms, multi-site collection, rain seed cycles and expiry, and atomic saves")
	quit(0 if failures == 0 else 1)
