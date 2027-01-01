extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func fixture(count: int = 6) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.elapsed = 50.0
	c.workers = count
	c.food = 10.0
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role,0)
	c.set_work_priority("foraging",2)
	return c

func active_plant_trips(c: Colony) -> int:
	var count := 0
	for ant in c.agents:
		if ant.phase in ["outbound","collect"] and ant.cargo_kind == "plant":
			count += 1
	return count

func rest_all(c: Colony) -> void:
	for id in 6:
		check(c.set_surface_priority(id,0),"Could not rest a known surface source")

func write_data(data: Dictionary, name_: String) -> void:
	var file := FileAccess.open("user://"+name_,FileAccess.WRITE)
	file.store_string(JSON.stringify(data));file.close()

func verify_priority_and_reservations() -> void:
	var c := fixture()
	check(c.surface_priority(0) == 1 and c.surface_priority(5) == 1,"Sources do not start at Normal")
	var original := c.surface_sites.duplicate(true)
	check(not c.set_surface_priority(-1,2) and not c.set_surface_priority(6,0) and not c.set_surface_priority(0,-1) and not c.set_surface_priority(0,3),"Unknown or out-of-range source priority accepted")
	check(c.surface_priority(-1) == -1 and c.surface_sites == original,"Rejected priority changed a source")
	# The distant fruit site must be chosen before nearer normal food. Once
	# its four actual units are reserved, remaining workers use another site.
	check(c.set_surface_priority(5,2),"Could not prioritize the distant source")
	check(c.set_surface_priority(0,0),"Could not rest the nearest source")
	for tick in 14:
		c.tick_workers()
	check(c.agents[0].phase == "outbound" and c.agents[0].forage_site == 5,"First real forager ignored the distant Priority source")
	check(c.agents[1].phase == "outbound" and c.agents[1].forage_site == 5,"Unreserved Priority stock did not attract another forager")
	var reserved_count := 0
	var fallback_count := 0
	for ant in c.agents:
		if ant.phase in ["outbound","collect"]:
			check(ant.forage_site != 0,"A new forager departed for a Rest source")
			if ant.forage_site == 5:
				reserved_count += 1
			else:
				fallback_count += 1
	check(reserved_count == 2 and fallback_count > 0,"Foragers oversubscribed the four-unit Priority source instead of falling back")
	check(c.surface_site_at(5).remaining == 4,"Choosing priority created or removed food before collection")
	var empty := fixture(1)
	empty.set_surface_priority(5,2)
	empty.surface_site_at(5).remaining = 0.0
	empty.surface_site_at(5).regrow_clock = Colony.SITE_REGROW_DELAY
	empty.tick_workers()
	check(empty.agents[0].phase == "outbound" and empty.agents[0].forage_site != 5,"An empty Priority source prevented fallback to available Normal food")

func verify_rest_preserves_real_deliveries() -> void:
	var c := fixture(1)
	rest_all(c)
	c.set_surface_priority(0,2)
	c.tick_workers()
	var ant: Dictionary = c.agents[0]
	check(ant.phase == "outbound" and ant.forage_site == 0,"Could not start the reserved trip before resting its source")
	var phase: String = ant.phase
	var travel := float(ant.travel)
	var stock := float(c.surface_site_at(0).remaining)
	c.set_surface_priority(0,0)
	check(ant.phase == phase and ant.travel == travel and ant.forage_site == 0,"Rest cancelled or redirected an existing trip")
	for tick in 500:
		c.tick_workers()
		if c.delivered > 0:
			break
	check(c.delivered == 2.0 and c.food == 12.0 and c.surface_site_at(0).remaining == stock-2.0,"Rest lost or duplicated a reserved source pickup/delivery")
	var state := c.surface_sites.duplicate(true)
	for tick in 40:
		c.tick_workers()
	check(active_plant_trips(c) == 0 and c.agents[0].phase == "idle" and c.food == 12.0 and c.surface_sites == state,"All-Rest colony created another trip or income")
	# Rest affects future assignments, not ecological recovery.
	c.surface_site_at(2).remaining = 0.0
	c.surface_site_at(2).regrow_clock = Colony.SITE_REGROW_DELAY
	for tick in 300:
		c.tick_workers()
	check(c.surface_site_at(2).remaining == 10.0 and c.surface_priority(2) == 0 and active_plant_trips(c) == 0,"A Rest source failed to regrow or was automatically reactivated")

func verify_safety_and_manual_contracts() -> void:
	var off := fixture(4)
	off.set_surface_priority(5,2)
	off.set_work_priority("foraging",0)
	for tick in 16:
		off.tick_workers()
	check(active_plant_trips(off) == 0,"Priority source overrode global Foraging Off")
	var danger := fixture(4)
	danger.set_surface_priority(5,2)
	danger.elapsed = Colony.DANGER_START+1.0
	check(danger.sheltering(),"Safety fixture is not in the predator warning")
	for tick in 16:
		danger.tick_workers()
	check(active_plant_trips(danger) == 0 and danger.surface_priority(5) == 2,"Priority source overrode sheltering or lost its saved choice")
	var full := fixture(4)
	full.food = full.food_capacity()
	full.set_surface_priority(5,2)
	for tick in 16:
		full.tick_workers()
	check(active_plant_trips(full) == 0,"Priority source sent workers into a full store")
	var manual := fixture(2)
	check(manual.plan_room("PANTRY_ROOM",0),"Could not prepare manual supplier fixture")
	manual.room_at(0).progress = 1.0
	manual.set_assignment_mode(true)
	check(manual.assign_agent_to_room(1,0),"Could not reserve a manual supplier")
	rest_all(manual)
	for tick in 30:
		manual.tick_workers()
	check(active_plant_trips(manual) == 0 and manual.agents[0].assigned_room == 0,"Rest ignored manual supplier policy or cancelled its room reservation")
	# No-source availability must not steal enabled care/handling work.
	var care := fixture(4)
	rest_all(care)
	care.brood = [{"id":1,"caste":"worker","stage":1,"age":0.0}]
	care.next_brood_id = 2
	care.set_work_priority("nursing",2)
	care.tick_workers()
	check(care.agents.any(func(a): return a.phase == "nursing"),"Rest sources kept the scheduler selecting impossible foraging instead of brood care")

func verify_saves_and_migration() -> void:
	var c := fixture(1)
	c.set_surface_priority(0,0)
	c.set_surface_priority(2,2)
	check(c.save_game("user://source_policy.json") == OK,"Could not save source priorities")
	var restored := Colony.new()
	check(restored.load_game("user://source_policy.json") and restored.surface_priority(0) == 0 and restored.surface_priority(2) == 2,"Source priorities did not survive save/load")
	var valid: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://source_policy.json"))
	var before := restored.snapshot()
	for bad_priority in [-1,3,0.5,true,"high",null]:
		var broken := valid.duplicate(true)
		broken.surface_sites[2].priority = bad_priority
		write_data(broken,"bad_source_policy.json")
		check(not restored.load_game("user://bad_source_policy.json") and restored.snapshot() == before,"Malformed source priority changed the live colony")
	var missing := valid.duplicate(true)
	missing.surface_sites[2].erase("priority")
	write_data(missing,"bad_source_policy.json")
	check(not restored.load_game("user://bad_source_policy.json") and restored.snapshot() == before,"Missing v18 priority was accepted or mutated the live colony")
	# A v17-shaped save preserves an existing distant source trip and supplies
	# Normal for every source rather than inheriting an unrelated live choice.
	var legacy := fixture(1)
	legacy.set_surface_priority(5,2)
	legacy.tick_workers()
	var old_trip: Dictionary = legacy.agents[0].duplicate(true)
	var old_point := legacy.worker_route_position(old_trip,float(old_trip.travel))
	var data := legacy.snapshot()
	data.version = 17
	for site in data.surface_sites:
		site.erase("priority")
	write_data(data,"legacy_source_policy.json")
	check(restored.load_game("user://legacy_source_policy.json"),"v17 source policy migration failed")
	for id in 6:
		check(restored.surface_priority(id) == 1,"Migration failed to choose Normal for an old source")
	check(restored.agents[0].forage_site == old_trip.forage_site and restored.worker_route_position(restored.agents[0],float(restored.agents[0].travel)).distance_to(old_point) < 0.001,"Migration moved or redirected an in-flight forager")

func _initialize() -> void:
	verify_priority_and_reservations()
	verify_rest_preserves_real_deliveries()
	verify_safety_and_manual_contracts()
	verify_saves_and_migration()
	if failures == 0:
		print("PASS: reserved Priority-first source selection, Rest future-only policy, exact live deliveries, fallback and regrowth, global safety/manual contracts, strict v18 saves and v17 migration")
	quit(0 if failures == 0 else 1)
