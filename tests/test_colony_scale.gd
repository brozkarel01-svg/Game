extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)

func fixture(count: int) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = count
	c.food = 35.0
	c.away_mode = true
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role,0)
	return c

func complete(c: Colony, kind: String, slot: int) -> void:
	check(c.plan_room(kind,slot),"Could not prepare scale fixture chamber %d" % slot)
	if not c.room_at(slot).is_empty():
		c.room_at(slot).progress = 1.0

func housed(count: int, living: int = 5) -> Colony:
	var c := fixture(count)
	for slot in 5:
		complete(c,"LIVING_ROOM" if slot < living else "PANTRY_ROOM",slot)
	complete(c,"PANTRY_ROOM",5)
	for i in c.agents.size():
		c.agents[i].caste = Colony.CASTES[i % Colony.CASTES.size()]
	return c

func write_data(data: Dictionary) -> void:
	var f := FileAccess.open("user://scale_colony.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"",true,true))
	f.close()

func reject_atomic(c: Colony, data: Dictionary, description: String) -> void:
	var before := c.snapshot()
	write_data(data)
	check(not c.load_game("user://scale_colony.json"),description+" was accepted")
	check(c.snapshot() == before,description+" changed the live colony")

func capacity_and_births() -> void:
	var c := fixture(0)
	check(c.population_capacity() == 8,"Starting housing no longer protects the founding colony")
	var expected := [50,75,100,125,150,150]
	for slot in 6:
		check(c.plan_room("LIVING_ROOM",slot),"Could not plan progressive housing")
		check(c.population_capacity() == (8 if slot == 0 else expected[slot-1]),"An unfinished Living chamber granted capacity")
		c.room_at(slot).progress = 1.0
		check(c.population_capacity() == expected[slot],"Completed Living chambers did not expand housing progressively")
	var near := housed(149)
	near.brood = [{"id":1,"caste":"worker","stage":2,"age":9.9}]
	near.next_brood_id = 2
	near.lay_clock = 9.0
	near.tick()
	check(near.workers == 150 and near.brood.is_empty() and near.agents.size() == 150,"The reserved final pupa did not become exactly the 150th adult")
	var prior_food := near.food
	near.lay_clock = 9.0
	near.tick()
	check(near.workers == 150 and near.brood.is_empty(),"Queen laid an extra egg beyond the colony limit")
	check(is_equal_approx(prior_food-near.food,Colony.STEP*0.318),"Blocked laying spent egg food")
	var reserved := housed(149)
	reserved.lay_clock = 9.0
	reserved.tick()
	check(reserved.workers == 149 and reserved.brood.size() == 1,"One remaining population place did not reserve exactly one egg")
	reserved.lay_clock = 9.0
	reserved.tick()
	check(reserved.workers == 149 and reserved.brood.size() == 1,"Existing brood did not reserve the final population place")
	# Reducing housing does not delete adults or free space for more eggs.
	var crowded := housed(150)
	check(crowded.request_removal(4),"Could not backfill an unneeded leaf housing chamber")
	check(crowded.population_capacity() == 125 and crowded.workers == 150,"Housing reduction deleted adults or retained its capacity")
	crowded.lay_clock = 9.0
	crowded.tick()
	check(crowded.workers == 150 and crowded.brood.is_empty(),"Overcrowding produced another egg")
	check(crowded.save_game("user://scale_crowded.json") == OK,"Overcrowded colony could not save")
	check(Colony.new().load_game("user://scale_crowded.json"),"Valid existing population above reduced housing could not reload")

func live_scale(count: int) -> Colony:
	var c := housed(count,1 if count == 50 else 5)
	c.set_work_priority("foraging",2)
	c.set_work_priority("guarding",1)
	var start_food := c.food
	var saw_forager := false
	var start := Time.get_ticks_usec()
	for i in 400:
		c.tick()
		saw_forager = saw_forager or c.role_counts().foraging > 0
	var elapsed_ms := float(Time.get_ticks_usec()-start)/1000.0
	print("SCALE_BENCH ",count," adults,100 simulation seconds,",elapsed_ms," ms headless")
	check(c.workers == count and c.lost_workers == 0,"Well-fed scale fixture lost adults")
	check(c.delivered > 0 and saw_forager,"Large colony stopped assigning or delivering real surface food")
	var consumed: float = {50:21.8,150:31.8}[count]
	check(is_equal_approx(c.food,start_food+c.delivered-consumed),"Adult food budget created or lost food at scale")
	check(c.brood.is_empty(),"Population cap permitted hidden brood while feeding")
	var ids: Dictionary = {}
	for ant in c.agents:
		check(not ids.has(int(ant.id)),"Scale colony reused a stable worker ID")
		ids[int(ant.id)] = true
	check(ids.size() == count,"Scale colony lost its stable adult records")
	return c

func _initialize() -> void:
	capacity_and_births()
	live_scale(50)
	var c := live_scale(150)
	check(c.save_game("user://scale_colony.json") == OK,"150 adults could not save")
	var restored := Colony.new()
	check(restored.load_game("user://scale_colony.json"),"150-adult save failed validation")
	check(restored.workers == 150 and restored.agents.size() == 150 and restored.caste_counts() == c.caste_counts(),"150-adult load changed caste populations")
	for caste in Colony.CASTES:
		check(restored.caste_counts()[caste] == 25,"A caste disappeared from the 150-adult round trip")
	var motion := AntMotion.new()
	motion.update(c,c.agents,c.elapsed,0)
	var delta := 1.0/60.0
	for frame in 48:
		var prior: Dictionary = {}
		for id in motion.poses:
			prior[id] = motion.poses[id].position
		c.advance(delta)
		motion.update(c,c.agents,c.elapsed,delta)
		check(motion.poses.size() == 150,"Scale motion lost a stable actor")
		for id in motion.poses:
			var point: Vector2 = motion.poses[id].position
			check(point.is_finite() and point.distance_to(prior[id]) <= AntMotion.SPEED*delta+0.03,"A 150-colony actor teleported or became non-finite")
	var bad := c.snapshot()
	bad.workers = 151
	reject_atomic(restored,bad,"151-adult save")
	bad = c.snapshot()
	bad.brood = [{"id":1,"caste":"worker","stage":2,"age":9.9}]
	bad.next_brood_id = 2
	reject_atomic(restored,bad,"Combined adults and brood above 150")
	if failures == 0:
		print("PASS: progressive 8/50/75/100/125/150 housing, reserved final birth, safe housing reduction, real 150-adult feeding/jobs, six-caste saves, stable motion IDs and atomic hard-cap validation")
	quit(0 if failures == 0 else 1)
