extends SceneTree

const Guidance = preload("res://scripts/colony_guidance.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func expect(c: Colony, key: String, action: String = "", paused: bool = false) -> Dictionary:
	var result := Guidance.describe(c, paused)
	check(result.text_key == key, "Expected %s, got %s" % [key, result.text_key])
	if action != "":
		check(result.action == action, "Wrong action for " + key)
	check(result.quest_id == c.quest_status().id, "Guidance invented a separate quest order")
	return result

func fixture(count: int = 1) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.founding_progress = 1.0
	c.elapsed = 50.0
	c.workers = count
	c.food = 10.0
	c.sync_agents()
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)
	c.set_work_priority("foraging", 1)
	check(c.claim_quest() and c.claim_quest(), "Could not claim real founding and worker milestones")
	return c

func rest_all(c: Colony) -> void:
	for site in c.surface_sites:
		c.set_surface_priority(int(site.id), 0)

func supplier() -> Colony:
	var c := fixture()
	check(c.plan_room("PANTRY_ROOM", 0), "Could not prepare manual Food store")
	c.room_at(0).progress = 1.0
	c.set_assignment_mode(true)
	check(c.assign_agent_to_room(int(c.agents[0].id), 0), "Could not reserve manual supplier")
	c.set_work_priority("foraging", 0)
	return c

func founding_and_rewards() -> void:
	var c := Colony.new()
	var before := c.snapshot()
	expect(c, "GUIDANCE_FOUNDING", "quest")
	expect(c, "GUIDANCE_PAUSED", "resume", true)
	check(c.snapshot() == before, "Reading fresh guidance changed simulation or wallet")
	c.advance(Colony.FOUNDING_DURATION)
	var wallet := c.fungus
	var ready := expect(c, "GUIDANCE_REWARD_READY", "quests")
	check(ready.can_claim and ready.completed and ready.quest_id == "safe_chamber", "Completed founding did not retain the real reward state")
	check(c.fungus == wallet and c.quest_claimed == 0, "Guidance automatically claimed a reward")
	check(c.claim_quest(), "Could not advance to the first-worker quest")
	expect(c, "GUIDANCE_WAIT_EGG")
	c.advance(4.0)
	check(not c.brood.is_empty() and c.workers == 0, "Fixture has no real first brood")
	expect(c, "GUIDANCE_FIRST_BROOD")
	c.advance(40.0)
	check(c.workers > 0, "First brood did not become an adult")
	expect(c, "GUIDANCE_REWARD_READY", "quests")
	var full := fixture()
	full.delivered = 4.0
	full.fungus = Colony.MAX_FUNGUS
	expect(full, "QUEST_WALLET_FULL", "quests")
	check(full.quest_claimed == 2 and full.fungus == Colony.MAX_FUNGUS, "Full-wallet guidance consumed an unclaimable reward")
	var finished := fixture()
	for i in Colony.QUESTS.size():
		finished.quest_progress[i] = int(Colony.QUESTS[i].target)
	finished.quest_claimed = Colony.QUESTS.size()
	var complete := expect(finished, "GUIDANCE_PATH_COMPLETE", "quests")
	check(complete.all_claimed and not complete.can_claim, "Finished path acquired a new quest or reward")

func source_policies_and_recovery() -> void:
	var c := fixture()
	rest_all(c)
	var before := c.snapshot()
	var rested := expect(c, "GUIDANCE_ALL_REST", "surface")
	check(rested.source_id == 0 and c.surface_priority(rested.source_id) == 0, "Rest guidance did not identify an actual stocked Rest source")
	check(c.snapshot() == before, "Guidance changed source policies or advanced clocks")
	for i in 20:
		c.tick_workers()
	check(c.role_counts().foraging == 0, "All-Rest fixture unexpectedly launched collecting")
	c.set_surface_priority(2, 1)
	c.surface_site_at(2).remaining = 0.0
	c.surface_site_at(2).regrow_clock = 5.0
	var depleted := expect(c, "GUIDANCE_DEPLETED", "surface")
	check(depleted.source_id == 2, "Depleted guidance selected a source that was not allowed")
	for i in 20:
		c.tick_workers()
	check(c.surface_site_at(2).remaining > 0, "Allowed empty source did not actually regrow")
	expect(c, "GUIDANCE_COLLECTING", "foraging")
	# A fractional legacy remainder is not an empty site with a growth timer.
	var fractional := fixture()
	rest_all(fractional)
	fractional.set_surface_priority(0, 1)
	fractional.surface_site_at(0).remaining = 0.1
	check(Guidance.describe(fractional).text_key != "GUIDANCE_DEPLETED", "Guidance invented regeneration for a nonempty legacy remainder")

func real_trips_and_capacity() -> void:
	var c := fixture()
	c.tick_workers()
	check(c.agents[0].phase == "outbound", "Foraging fixture never departed")
	expect(c, "GUIDANCE_COLLECTING", "foraging")
	rest_all(c)
	expect(c, "GUIDANCE_COLLECTING", "foraging")
	for i in 400:
		c.tick_workers()
		if c.agents[0].phase == "return" and c.agents[0].cargo > 0:
			break
	check(c.agents[0].phase == "return" and c.agents[0].cargo > 0, "Rest source did not finish its reserved pickup")
	c.set_work_priority("foraging", 0)
	expect(c, "GUIDANCE_DELIVERY", "food")
	c.elapsed = Colony.DANGER_START + 1.0
	expect(c, "GUIDANCE_DELIVERY", "food")
	c.food = c.food_capacity()
	expect(c, "GUIDANCE_FOOD_CAPACITY", "food")
	var reserved := fixture()
	reserved.food = reserved.food_capacity() - 2.0
	reserved.tick_workers()
	check(reserved._incoming_plant_food() == 2.0, "Capacity fixture has no real pickup reservation")
	expect(reserved, "GUIDANCE_COLLECTING", "foraging")
	var recalled := fixture()
	recalled.tick_workers()
	recalled.set_work_priority("foraging", 0)
	expect(recalled, "GUIDANCE_FORAGING_OFF", "foraging")
	recalled.tick_workers()
	check(recalled.agents[0].phase not in ["outbound", "collect"], "Foraging Off did not actually recall its empty collector")
	var safe := fixture()
	safe.elapsed = Colony.DANGER_START + 1.0
	expect(safe, "GUIDANCE_SHELTERING", "foraging")
	safe.tick_workers()
	check(safe.role_counts().foraging == 0, "Sheltering fixture dispatched a collector")
	safe.away_mode = true
	check(Guidance.describe(safe).text_key != "GUIDANCE_SHELTERING", "Guidance invented sheltering while safe offline progress ignores danger")

func manual_exceptions_and_busy_work() -> void:
	var c := supplier()
	expect(c, "GUIDANCE_WAIT_SUPPLY", "foraging")
	c.tick_workers()
	check(c.agents[0].phase == "outbound" and c.work_priority("foraging") == 0, "Manual supplier did not exercise the real automatic-Off exception")
	expect(c, "GUIDANCE_COLLECTING", "foraging")
	var rested := supplier()
	rest_all(rested)
	expect(rested, "GUIDANCE_ALL_REST", "surface")
	rested.tick_workers()
	check(rested.agents[0].phase == "room_service", "Rested manual supplier did not start its real maintenance visit")
	rested.set_surface_priority(0, 1)
	expect(rested, "GUIDANCE_BUSY", "foraging")
	var remembered := supplier()
	remembered.set_assignment_mode(false)
	expect(remembered, "GUIDANCE_FORAGING_OFF", "foraging")
	var removed := supplier()
	check(removed.request_removal(0), "Could not remove a reserved Food store")
	expect(removed, "GUIDANCE_FORAGING_OFF", "foraging")
	var guard := fixture()
	check(guard.plan_room("GUARD_ROOM", 0), "Could not prepare a non-supplier manual assignment")
	guard.room_at(0).progress = 1.0
	guard.set_assignment_mode(true)
	guard.assign_agent_to_room(int(guard.agents[0].id), 0)
	guard.set_work_priority("foraging", 0)
	expect(guard, "GUIDANCE_FORAGING_OFF", "foraging")

func planned_goal_uses_existing_queue() -> void:
	var c := fixture(4)
	c.delivered = 4.0
	check(c.claim_quest(), "Could not advance to the Nursery goal")
	c.food = 30.0
	var slot := c.plan_room_at("NURSERY_ROOM", Vector2(-140, 620))
	check(slot >= MapLayout.SLOT_COUNT, "Could not plan the quest's required chamber")
	expect(c, "GUIDANCE_DIGGING_OFF", "foraging")
	c.set_work_priority("digging", 2)
	expect(c, "GUIDANCE_BUILD_QUEUED", "foraging")
	c.tick_workers()
	expect(c, "GUIDANCE_BUILDING", "foraging")
	check(c.rooms.size() == 1 and c.room_at(slot).progress < 1, "Reading construction guidance duplicated or completed a room")

func _initialize() -> void:
	founding_and_rewards()
	source_policies_and_recovery()
	real_trips_and_capacity()
	manual_exceptions_and_busy_work()
	planned_goal_uses_existing_queue()
	if failures == 0:
		print("PASS: existing quest guidance, real founding/brood/rewards, source policies and recovery, reserved trips/deliveries, storage/safety, manual supplier exceptions and construction queue without automatic actions")
	quit(0 if failures == 0 else 1)
