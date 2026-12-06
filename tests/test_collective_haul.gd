extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(message)
func fixture() -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.elapsed = 140
	c.enemy_cycle = 0
	c.enemy_health = 0
	c.defeated_predators = 1
	c.workers = 3
	c.food = 35
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role,0)
	c.set_work_priority("foraging",2)
	c._create_carcass(0,Vector2(429,249))
	return c
func checkpoint(c: Colony, label_: String) -> Colony:
	check(c.save_game("user://collective.json") == OK,"Save failed during "+label_)
	var loaded := Colony.new()
	check(loaded.load_game("user://collective.json"),"Reload failed during "+label_)
	check(loaded.carcasses_delivered == c.carcasses_delivered and is_equal_approx(loaded.carcass_remaining,c.carcass_remaining),"Reload changed finite biomass during "+label_)
	if not c.carcass_haul.is_empty():
		check(loaded.haul_position().distance_to(c.haul_position()) < 0.001,"Reload moved a shared carcass during "+label_)
	return loaded

func check_previous_entrance(c: Colony) -> void:
	var route := c.haul_path()
	var start := Colony._haul_surface_start(route, NestArt.surface_tunnel())
	assert(start >= 1)
	var old_route := route.slice(0, start)
	old_route.append_array(NestArt.legacy_surface_tunnel())
	old_route.append(route[-1])
	var data := c.snapshot(false)
	data.carcass_haul.path = Colony._save_path(old_route)
	var path := "user://old-haul-entrance.json"
	assert(Colony.write_snapshot_file(path, JSON.stringify(data)) == OK)
	var restored := Colony.new()
	check(restored.load_game(path),"An active haul from the previous entrance could not be loaded")
	if restored.carcass_haul.is_empty():
		return
	check(restored.haul_path() == route and restored.carcass_haul.ids == c.carcass_haul.ids, "The old haul did not reconnect to the new entrance")
	check(is_equal_approx(restored.carcass_haul.progress, c.carcass_haul.progress), "The entrance update lost saved hauling progress")
	for i in c.agents.size():
		check(is_equal_approx(restored.agents[i].travel, c.agents[i].travel), "The entrance update moved the saved escorts relative to the load")
	checkpoint(restored,"converted entrance route")
	data.carcass_haul.path[start][0] += 3.0
	assert(Colony.write_snapshot_file(path, JSON.stringify(data)) == OK)
	check(not Colony.new().load_game(path), "A modified old haul route bypassed validation")

func lone_worker_recovers() -> void:
	var c := fixture()
	c.workers = 1
	c.agents.resize(1)
	check(c.plan_room("PROCESSING_ROOM",0),"Could not prepare lone-worker processor")
	c.room_at(0).progress = 1.0
	c.food = 0.5
	var fed_before_helper := false
	for tick in 2400:
		c.advance(Colony.STEP)
		if c.workers == 1:
			fed_before_helper = fed_before_helper or c.delivered > 0
		if c.carcasses_delivered > 0:
			break
	check(fed_before_helper,"Lone worker was trapped waiting at a corpse instead of feeding the colony")
	check(c.workers > 1 and c.next_brood_id > 1,"Lone-worker colony did not raise a hauling helper")
	check(c.carcasses_delivered == 1 and c.carcass_remaining == 0 and c.raw_protein == 18,"Recovered colony did not deliver the intact 18-unit corpse")
	checkpoint(c,"lone-worker recovery")
func manual_reservation_does_not_supply_helper() -> void:
	var c := fixture()
	c.workers = 2
	c.agents.resize(2)
	check(c.plan_room("PROCESSING_ROOM",0),"Could not prepare manual-reservation processor")
	c.room_at(0).progress = 1.0
	c.set_assignment_mode(true)
	check(c.assign_agent_to_room(int(c.agents[1].id),0),"Could not reserve the other worker for its room")
	var hauling_seen := false
	for tick in 240:
		c.tick_workers()
		hauling_seen = hauling_seen or not c.carcass_haul.is_empty()
	check(not hauling_seen,"A manually reserved worker incorrectly counted as an available hauling helper")
	check(c.delivered > 0,"The unreserved worker stopped foraging while its only helper was reserved")
	check(c.carcass_remaining == 18 and c.raw_protein == 0,"An unavailable hauling team moved or consumed the corpse")
	check(c.agents[1].assigned_room == 0,"Hauling stole the other worker's manual room reservation")
func last_survivor_is_released() -> void:
	var c := fixture()
	check(c.plan_room("PROCESSING_ROOM",0),"Could not prepare survivor processor")
	c.room_at(0).progress = 1.0
	for tick in 600:
		c.tick_workers()
		if not c.carcass_haul.is_empty() and float(c.carcass_haul.progress) < 0.9:
			break
	check(not c.carcass_haul.is_empty() and c.carcass_haul.phase == "moving","Survivor fixture never began hauling")
	if c.carcass_haul.is_empty():
		return
	var body := c.haul_position()
	c._lose_worker(2)
	c._lose_worker(1)
	c.tick_workers()
	check(c.workers == 1 and c.carcass_haul.ids.is_empty(),"The last survivor remained assigned to an impossible haul")
	check(c.agents[0].phase not in ["haul_outbound","haul_wait","haul_return"],"The last survivor was not released to ordinary work")
	check(c.haul_position().distance_to(body) < 0.001 and c.carcass_remaining == 18 and c.raw_protein == 0,"Losing the hauling team moved or consumed the shared body")
	c = checkpoint(c,"released last survivor")
	var delivered_before := c.delivered
	for tick in 400:
		c.tick_workers()
		if c.delivered > delivered_before:
			break
	check(c.delivered > delivered_before,"The released survivor never resumed plant-food delivery")
	check(c.haul_position().distance_to(body) < 0.001,"An unsupported body moved while the survivor foraged")
func _initialize() -> void:
	lone_worker_recovers()
	manual_reservation_does_not_supply_helper()
	last_survivor_is_released()
	var c := fixture()
	for i in 40:
		c.tick_workers()
	check(c.carcass_haul.is_empty() and c.carcass_remaining == 18 and c.raw_protein == 0,"Whole spider was retrieved before Processing chamber")
	check(c.plan_room("PROCESSING_ROOM",0),"Could not prepare processor")
	for i in 20:
		c.tick_workers()
	check(c.carcass_haul.is_empty(),"Unfinished Processing chamber unlocked retrieval")
	c.room_at(0).progress = 1.0
	for ant in c.agents:
		ant.phase = "idle"
		ant.travel = 0.0
		ant.cargo = 0.0
	var motion := AntMotion.new()
	motion.update(c,c.agents,c.elapsed,0)
	c.tick_workers()
	check(c.carcass_haul.ids.size() == 3 and c.carcass_haul.progress == 1 and c.haul_status().ready == 0,"Team skipped its physical approach")
	checkpoint(c,"approach")
	var first_movement := false
	var saved_midway := false
	var pulling_seen := false
	var last_body := c.haul_position()
	var old_progress := 1.0
	var previous: Dictionary = motion.poses.duplicate(true)
	var delta := 1.0/60.0
	for frame in 9000:
		if frame % 15 == 0:
			old_progress = float(c.carcass_haul.get("progress",0.0))
			c.tick_workers()
		var current := float(c.carcass_haul.get("progress",0.0))
		var interpolated := lerpf(old_progress,current,float(frame%15)/15.0)
		motion.update(c,c.agents,c.elapsed+frame*delta,delta,{"haul_progress":interpolated})
		for id in motion.poses:
			check(motion.poses[id].position.distance_to(previous[id].position) <= AntMotion.SPEED*delta+0.03,"A hauling escort jumped through soil")
			pulling_seen = pulling_seen or motion.poses[id].get("pulling",false)
		previous = motion.poses.duplicate(true)
		if not c.carcass_haul.is_empty():
			check(c.raw_protein == 0 and c.carcass_remaining == 18,"Protein arrived before the whole body reached the processor")
			if current < old_progress and not first_movement:
				first_movement = true
				check(c.haul_status().ready >= Colony.HAUL_MIN_ANTS,"Body moved without an arrived group")
				var nearby := 0
				for pose in motion.poses.values():
					if pose.position.distance_to(c.haul_position(interpolated)) < 35:
						nearby += 1
				check(nearby >= 2,"Shared body moved before two visible ants arrived")
			var body := c.haul_position(interpolated)
			check(body.distance_to(last_body) <= Colony.HAUL_SPEED*delta+0.03,"Visible whole body jumped between simulation ticks")
			last_body = body
			if current < 0.65 and current > 0.3 and not saved_midway:
				checkpoint(c,"moving whole spider")
				check_previous_entrance(c)
				saved_midway = true
		else:
			break
	check(first_movement and saved_midway and pulling_seen,"Whole-body retrieval missed visible collective movement")
	check(c.carcasses_delivered == 1 and c.carcass_remaining == 0 and c.raw_protein == 18 and c.protein_food == 0,"Shared delivery lost, duplicated or prematurely cooked its 18 raw units")
	var core_claims := c.quest_claimed
	var wallet := c.fungus
	check(c.bonus_quest_status().can_claim and c.claim_bonus_quest() and c.fungus == wallet+3,"First whole delivery did not grant its explicit bonus")
	check(not c.claim_bonus_quest() and c.quest_claimed == core_claims,"Bonus repeated or changed core quest order")
	var loaded := checkpoint(c,"delivered body and claimed bonus")
	check(loaded.bounty_claimed and not loaded.claim_bonus_quest(),"Reload granted the same bounty twice")
	c.bounty_claimed = false
	c.fungus = Colony.MAX_FUNGUS
	check(not c.claim_bonus_quest() and not c.bounty_claimed,"A full wallet lost the pending optional bounty")
	c.fungus -= 3
	check(c.claim_bonus_quest() and c.fungus == Colony.MAX_FUNGUS,"Pending bounty could not be claimed after making room")
	if failures == 0:
		print("PASS: Processing-gated whole-spider retrieval, lone-worker recovery, reserved helpers, survivor release, real group lift, smooth motion, finite raw deposit and saved one-time bounty")
	quit(0 if failures == 0 else 1)
