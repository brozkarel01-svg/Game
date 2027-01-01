extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func fixture() -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1.0
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.elapsed = 360.0 # Between visits.
	c.food = 100.0
	c.workers = 8
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role,0)
	c.set_work_priority("foraging",2)
	check(c.plan_room("PANTRY_ROOM",0),"Recovery fixture pantry could not be planned")
	c.room_at(0).progress = 1.0
	check(c.plan_room("PROCESSING_ROOM",3,0),"Recovery fixture processor could not be planned")
	c.room_at(3).progress = 1.0
	c.defeated_predators = 2
	c._create_carcass(0,Vector2(429,249))
	c._create_carcass(1,Vector2(400,249))
	return c

func ant_at(c: Colony, id: int) -> Dictionary:
	for ant in c.agents:
		if int(ant.id) == id:
			return ant
	return {}

func lose_id(c: Colony, id: int) -> void:
	for index in c.agents.size():
		if int(c.agents[index].id) == id:
			c._lose_worker(index)
			return
	check(false,"Recovery fixture could not find the requested lost escort")

func round_trip(c: Colony, description: String) -> Colony:
	check(c.save_game("user://haul_recovery.json") == OK,"Could not save "+description)
	var restored := Colony.new()
	check(restored.load_game("user://haul_recovery.json"),"Could not restore "+description)
	check(restored.carcasses_delivered == c.carcasses_delivered and is_equal_approx(restored.carcass_remaining,c.carcass_remaining),"Reload lost corpse ownership: "+description)
	if not c.carcass_haul.is_empty():
		check(not restored.carcass_haul.is_empty(),"Reload dropped active group: "+description)
		if not restored.carcass_haul.is_empty():
			check(restored.haul_position().distance_to(c.haul_position()) < 0.001,"Reload moved the corpse: "+description)
	return restored

func reject_atomic(c: Colony, data: Dictionary, description: String) -> void:
	var file := FileAccess.open("user://bad_haul_recovery.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(data));file.close()
	var before := c.snapshot()
	check(not c.load_game("user://bad_haul_recovery.json"),"Invalid haul accepted: "+description)
	check(c.snapshot() == before,"Invalid haul changed live state: "+description)

func _initialize() -> void:
	var c := fixture()
	c.tick_workers()
	check(not c.carcass_haul.is_empty() and c.carcass_haul.ids.size() == 3,"Three helpers were not reserved for recovery scenario")
	if c.carcass_haul.is_empty() or c.carcass_haul.ids.size() < 3:
		quit(1);return
	var late_id := int(c.carcass_haul.ids[2])
	# A helper from a distant resting chamber is still approaching while the
	# first arrived pair has enough strength to begin pulling.
	ant_at(c,late_id).task_delay = 45.0
	for step in 400:
		c.tick_workers()
		if c.carcass_haul.phase == "moving":
			break
	check(c.carcass_haul.phase == "moving" and ant_at(c,late_id).phase == "haul_outbound","Fixture did not retain a genuinely late third helper")
	var pullers: Array[int] = []
	for ant in c.agents:
		if ant.phase == "haul_return":
			pullers.append(int(ant.id))
	check(pullers.size() == 2,"Moving body did not have exactly its arrived pair")
	var held := c.haul_position()
	for id in pullers:
		lose_id(c,id)
	# No repair tick is allowed before saving: death can occur immediately
	# before a browser checkpoint or autosave at the end of a simulation tick.
	c = round_trip(c,"immediately after both pulling escorts were lost")
	check(c.haul_position().distance_to(held) < 0.001,"Losing the pair rewound the body")
	c.tick_workers()
	check(ant_at(c,late_id).phase == "haul_outbound","A distant survivor was promoted to an arrived helper")
	check(int(c.haul_status().ready) == 0 and c.haul_position().distance_to(held) < 0.001,"The body moved with only remote helpers")
	check(not c.request_removal(3),"Active group destination could be backfilled")
	var data := c.snapshot()
	var duplicate := data.duplicate(true)
	duplicate.carcass_haul.ids.append(duplicate.carcass_haul.ids[0])
	reject_atomic(c,duplicate,"duplicate escort ID")
	var orphan := data.duplicate(true)
	orphan.carcass_haul.ids[0] = 99999
	reject_atomic(c,orphan,"nonexistent escort")
	var bounty := data.duplicate(true)
	bounty.bounty_claimed = true
	reject_atomic(c,bounty,"reward claimed before any delivery")
	# Processing is off, so the exact finite biomass is easy to audit. The
	# queued second spider may activate only after the first reaches the room.
	for step in 1800:
		c.tick_workers()
		if c.carcasses_delivered == 2:
			break
	check(c.carcasses_delivered == 2 and c.carcass_remaining == 0 and c.pending_carcasses.is_empty(),"Replacement helpers or queued second corpse never completed")
	check(is_equal_approx(c.raw_protein,36.0) and is_zero_approx(c.protein_food),"Recovery lost or duplicated finite corpse biomass")
	check(c.bonus_quest_status().completed and c.claim_bonus_quest(),"Real whole-body arrival did not unlock the bounty")
	var money := c.fungus
	check(not c.claim_bonus_quest() and c.fungus == money,"Optional bounty could be collected twice")
	c = round_trip(c,"both deliveries and claimed bounty")
	check(c.bounty_claimed and not c.claim_bonus_quest(),"Reload reset the optional reward")
	if failures == 0:
		print("PASS: immediate loss checkpoint, remote-helper readiness, held body recovery, protected destination, queued finite corpses, atomic IDs/bounty and one-time saved reward")
	quit(0 if failures == 0 else 1)
