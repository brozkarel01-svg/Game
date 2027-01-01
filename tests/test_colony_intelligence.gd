extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func fixture(count: int = 8) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = count
	c.food = 30
	c.sync_agents()
	return c

func complete(c: Colony, kind: String, slot: int, parent: int = -2) -> void:
	check(c.plan_room(kind, slot, parent), "Could not prepare " + kind)
	if not c.rooms.is_empty():
		c.rooms[-1].progress = 1.0

func priorities_off(c: Colony) -> void:
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role, 0)

func save_roundtrip(c: Colony) -> Colony:
	check(c.save_game("user://intelligence.json") == OK, "Could not save intelligence state")
	var restored := Colony.new()
	check(restored.load_game("user://intelligence.json"), "Intelligence state failed to restore")
	check(restored.snapshot() == c.snapshot(), "Save changed intelligence state")
	return restored

func supply_decisions() -> void:
	var c := fixture(12)
	complete(c, "NURSERY_ROOM", 0)
	complete(c, "LIVING_ROOM", 1)
	c.brood = [{"id": 1, "stage": 1, "age": 0.0}]
	c.next_brood_id = 2
	c.food = 0.1
	check(c.plan_room("PANTRY_ROOM", 2), "Could not prepare competing excavation")
	var previous := 0
	var saw_separation := false
	for tick in 10:
		c.tick_workers()
		var foragers := int(c.role_counts().foraging)
		check(foragers - previous <= 1, "A whole group departed in one simulation tick")
		if foragers == previous and foragers > 0:
			saw_separation = true
		previous = foragers
	check(saw_separation and previous >= 3, "Critical food did not recruit multiple staggered suppliers")
	check(c.role_counts().digging > 0 and c.role_counts().nursing > 0, "Urgent supplies permanently starved every specialist")
	check(c.behavior_status() == "food_urgent", "Urgent food behavior was not reported")
	c = save_roundtrip(c)
	c.set_work_priority("foraging", 0)
	for i in 20:
		c.tick_workers()
	for agent in c.agents:
		check(agent.phase not in ["outbound", "collect"], "Explicit Foraging Off was ignored")
	var full := fixture(20)
	priorities_off(full)
	full.set_work_priority("foraging", 2)
	full.food = full.food_capacity() - 1
	for i in 20:
		full.tick_workers()
	check(full.role_counts().foraging == 1, "Incoming cargo did not reserve limited storage space")
	var scarce := fixture(20)
	priorities_off(scarce)
	scarce.set_work_priority("foraging", 2)
	scarce.surface_food = 1
	scarce.food = 5
	for i in 8:
		scarce.tick_workers()
	check(scarce.agents.filter(func(ant): return ant.cargo_kind == "plant" and ant.phase in ["outbound", "collect"]).size() <= 1, "Workers rushed a source already reserved by another forager")

func continuity_and_nearby_work() -> void:
	var c := fixture(6)
	complete(c, "NURSERY_ROOM", 0)
	complete(c, "NURSERY_ROOM", 1)
	complete(c, "LIVING_ROOM", 2)
	c.brood = [{"id": 1, "stage": 1, "age": 0.0}]
	c.next_brood_id = 2
	priorities_off(c)
	c.set_work_priority("nursing", 1)
	c.agents[0].slot = 1
	c.tick_workers()
	var nurse: Dictionary = c.agents[0]
	check(nurse.phase == "nursing" and int(nurse.slot) == 0, "Nurse chose a nearer chamber containing no brood")
	for i in 200:
		if c.active_nurses() > 0:
			break
		c.tick_workers()
	check(c.active_nurses() == 1, "Nurse never arrived")
	nurse.timer = Colony.STEP
	c.tick_workers()
	check(nurse.phase == "nursing" and nurse.task_delay == 0 and nurse.timer > Colony.STEP, "Care restarted its trip at each service cycle")
	check(c.assignment_reason(nurse) == "continuing_care", "Continued care reason missing")
	c = save_roundtrip(c)
	c.set_work_priority("nursing", 0)
	for i in 50:
		c.tick_workers()
	check(c.role_counts().nursing == 0, "Continuity ignored an explicit care Off")
	var handler := fixture(1)
	complete(handler, "NURSERY_ROOM", 0)
	complete(handler, "NURSERY_ROOM", 1)
	complete(handler, "PROCESSING_ROOM", 3, 0)
	complete(handler, "PROCESSING_ROOM", 4, 1)
	priorities_off(handler)
	handler.set_work_priority("processing", 2)
	handler.raw_protein = 4
	handler.agents[0].slot = 4
	handler.tick_workers()
	check(handler.agents[0].phase == "processing" and int(handler.agents[0].slot) == 4, "Handler crossed the nest to the first room instead of using its nearest processor")
	check(handler.raw_protein == 2 and handler.agents[0].processing_amount == 2, "Nearby assignment duplicated reserved protein")
	save_roundtrip(handler)
	var urgent := fixture(1)
	complete(urgent, "PROCESSING_ROOM", 0)
	urgent.food = 0.1
	urgent.raw_protein = 2.0
	urgent.agents[0].slot = 0
	urgent.tick_workers()
	check(urgent.agents[0].phase == "processing" and urgent.agents[0].processing_amount == 2, "A hungry colony ignored food already available for local processing")

func predator_awareness() -> void:
	var c := fixture(8)
	c.elapsed = Colony.DANGER_START
	c.agents[0].phase = "outbound"
	c.agents[0].travel = 0.7
	c.agents[1].phase = "collect"
	c.agents[1].travel = 1.0
	c.agents[2].phase = "return"
	c.agents[2].travel = 0.8
	c.agents[2].cargo = 2.0
	c.tick_workers()
	check(c.behavior_status() == "sheltering", "Warned predator did not trigger shelter behavior")
	check(c.agents[0].phase == "return" and c.agents[1].phase == "return", "Unprotected foragers did not turn home")
	check(c.agents[2].cargo == 2.0 and c.agents[2].phase == "return", "Safety response discarded loaded food")
	for worker in c.agents:
		check(worker.phase not in ["outbound", "collect", "carcass_outbound", "carcass_collect"], "New unprotected worker departed into a warned visit")
	check(c.dispatch_expedition(), "Sheltering blocked the player's explicit expedition")
	c.tick_workers()
	check(c.expedition_size == 3, "Automatic caution changed an explicit expedition")
	for worker in c.agents:
		if worker.get("expedition", false):
			check(worker.phase == "outbound" and c.assignment_reason(worker) == "ordered_expedition", "An ordered expedition was automatically recalled")
	save_roundtrip(c)
	c.elapsed = Colony.DANGER_START + Colony.DANGER_WARNING + Colony.DANGER_DURATION + 1
	check(not c.sheltering(), "Colony stayed sheltered after the visit ended")
	var away := fixture(3)
	away.elapsed = Colony.DANGER_START
	away.away_mode = true
	check(not away.sheltering(), "Safe offline progress stalled on an unseen threat")

func migration() -> void:
	var c := fixture(1)
	c.tick_workers()
	var old := c.snapshot()
	old.version = 10
	old.erase("departure_clock")
	var file := FileAccess.open("user://legacy10.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(old, "", true, true))
	file.close()
	var loaded := Colony.new()
	check(loaded.load_game("user://legacy10.json") and loaded.departure_clock == 0, "v10 migration failed")
	var broken := loaded.snapshot()
	broken.departure_clock = 2.0
	file = FileAccess.open("user://broken11.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(broken, "", true, true))
	file.close()
	check(not Colony.new().load_game("user://broken11.json"), "Invalid departure timer was accepted")

func _initialize() -> void:
	supply_decisions()
	continuity_and_nearby_work()
	predator_awareness()
	migration()
	if failures == 0:
		print("PASS: staggered needs-aware supplies, reserved storage/source, continuous care, nearby real work, safe predator recall and explicit missions, v11 migration")
	quit(0 if failures == 0 else 1)
