extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func fixture(count: int = 3) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.founding_progress = 1
	c.workers = count
	c.food = 35
	c.away_mode = true
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role,0)
	c.set_work_priority("digging",2)
	return c
func write_data(data: Dictionary, name: String) -> void:
	var f := FileAccess.open("user://"+name,FileAccess.WRITE)
	f.store_string(JSON.stringify(data));f.close()
func _initialize() -> void:
	var center := Vector2(165,634)
	var c := fixture()
	check(not c.can_raise_caste("miner") and not c.can_excavate_rock(),"Miner unlocked or available without a hall/adult")
	check(c.placement_error("FUNGUS_FARM",center) == "rock" and c.plan_room_at("FUNGUS_FARM",center) == -1,"Ordinary ants can plan through a rock")
	check(c.plan_room("REARING_ROOM",2),"Hall fixture could not be planned")
	c.rooms[0].progress = 1
	check(c.can_raise_caste("miner") and c.set_brood_caste("miner") and c.brood_caste_cost("miner") == 4,"Completed rearing hall did not unlock priced Miner brood")
	check(not c.can_excavate_rock(),"Selecting an egg created a free adult Miner")
	c.selected_brood_caste = "worker"
	var birth := fixture(1)
	birth.plan_room("REARING_ROOM",2)
	birth.rooms[0].progress = 1
	birth.set_brood_caste("miner")
	birth.lay_clock = 9
	var old_food := birth.food
	var consumed := 4.0 + Colony.STEP * birth.food_upkeep()
	birth.tick()
	check(birth.brood.size() == 1 and birth.brood[0].caste == "miner" and is_equal_approx(old_food-birth.food,consumed),"Miner egg did not consume its real four-food cost")
	birth.brood[0].stage = 2
	birth.brood[0].age = 13.9
	birth.tick()
	check(birth.workers == 2 and birth.agents[-1].caste == "miner" and birth.can_excavate_rock(),"Miner pupa did not become a functional adult")
	c.agents[0].caste = "miner"
	c.agents[1].caste = "digger"
	check(c.can_excavate_rock() and c.placement_error("FUNGUS_FARM",center) == "","Adult Miner did not enable stone plans")
	var target := c.plan_room_at("FUNGUS_FARM",center,-1)
	check(target >= 12,"Could not plan actual chamber inside stone")
	if target < 12:
		quit(1);return
	var room := c.room_at(target)
	check(room.rock_cut and room.progress == 0,"Stone vanished when its plan was placed")
	var reached_stone := false
	for i in 1600:
		c.tick()
		if c.work_hits_rock():
			reached_stone = true
			break
	check(reached_stone and room.progress > 0 and room.progress < 1,"Working face did not progressively reach rock")
	var paused_at := float(room.progress)
	c.agents[0].caste = "worker"
	c.clay_stock = 2
	for i in 24:
		c.tick()
	check(is_equal_approx(float(room.progress),paused_at),"Helpers advanced stone without a Miner")
	check(c.clay_stock == 2,"A blocked stone face spent clay without performing excavation")
	check(c.save_game("user://stone_stalled.json") == OK,"Stalled stone plan did not save")
	var no_miner := Colony.new()
	check(no_miner.load_game("user://stone_stalled.json") and not no_miner.can_excavate_rock() and is_equal_approx(float(no_miner.room_at(target).progress),paused_at),"Losing the Miner made a real rock plan unloadable")
	c.agents[0].caste = "miner"
	var arrived := false
	var first_advance := paused_at
	for i in 500:
		c.tick()
		if room.progress > paused_at:
			arrived = true
			first_advance = float(room.progress)
			check(c.agents[0].phase == "digging" and c.agents[0].work_delay == 0,"Stone advanced before the Miner reached its face")
			break
	check(arrived and first_advance-paused_at < 0.003,"Miner did not slowly chip the rock")
	check(c.save_game("user://stone_progress.json") == OK,"Mid-stone progress could not save")
	var loaded := Colony.new()
	check(loaded.load_game("user://stone_progress.json") and is_equal_approx(float(loaded.room_at(target).progress),float(room.progress)),"Reload changed partial stone excavation")
	for i in 5000:
		c.tick()
		if c.room_is_open(target):
			break
	check(c.room_is_open(target),"Miner never completed a real passable chamber through stone")
	var access := c.room_access_path(target)
	check(access.size() > 2 and access[-1].distance_to(center) < 0.01,"Finished stone chamber has no navigable access")
	c.agents[0].caste = "worker"
	check(not c.can_excavate_rock(),"Finished-opening persistence fixture still has a Miner")
	check(c.save_game("user://stone_complete.json") == OK,"Finished stone chamber did not save")
	check(loaded.load_game("user://stone_complete.json") and loaded.room_is_open(target) and loaded.room_access_path(target) == access,"Completed rock opening was lost with its Miner")
	# An authentic v14-shaped colony gains no stone permission on migration.
	var legacy := fixture(1).snapshot()
	legacy.version = 14
	for r in legacy.rooms:
		r.erase("rock_cut")
	for edge in legacy.connections:
		edge.erase("rock_cut")
	write_data(legacy,"legacy_stone.json")
	check(loaded.load_game("user://legacy_stone.json") and not loaded.can_excavate_rock(),"v14 migration changed ordinary ants into Miners")
	var bad := loaded.snapshot()
	bad.version = 14
	bad.connections = null
	write_data(bad,"bad_stone.json")
	var prior := loaded.snapshot()
	check(not loaded.load_game("user://bad_stone.json") and loaded.snapshot() == prior,"Malformed legacy rock data mutated the live colony")
	bad = c.snapshot()
	bad.rooms[-1].rock_cut = "yes"
	write_data(bad,"bad_stone.json")
	check(not loaded.load_game("user://bad_stone.json") and loaded.snapshot() == prior,"Non-boolean stone permission was accepted")
	if failures == 0:
		print("PASS: priced Miner brood, adult-only stone plans, helpers yield at stone, slow arrived chipping, persisted partial/full rock openings and v14 migration")
	quit(0 if failures == 0 else 1)
