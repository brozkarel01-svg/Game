extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func same_state(a: Variant, b: Variant) -> bool:
	if a is float and b is float:
		return absf(a - b) < 0.0000000001
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not same_state(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for index in a.size():
			if not same_state(a[index], b[index]):
				return false
		return true
	return a == b

func fixture(count: int = 8) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_progress = 1
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.workers = count
	c.food = 30
	c.sync_agents()
	return c

func complete(c: Colony, kind: String, slot: int) -> void:
	check(c.plan_room(kind, slot), "Could not prepare " + kind)
	c.rooms[-1].progress = 1.0

func disable(c: Colony) -> void:
	for role in Colony.WORK_ROLES:
		check(c.set_work_priority(role, 0), "Could not disable role " + role)

func write_data(data: Dictionary) -> void:
	var file := FileAccess.open("user://priorities.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()

func restore(c: Colony, description: String) -> Colony:
	check(c.save_game("user://priorities.json") == OK, "Could not save " + description)
	var loaded := Colony.new()
	check(loaded.load_game("user://priorities.json"), "Could not restore " + description)
	check(same_state(loaded.snapshot(), c.snapshot()), "Round trip changed " + description)
	return loaded

func balanced_assignment() -> void:
	var c := fixture(12)
	complete(c, "NURSERY_ROOM", 0)
	complete(c, "PANTRY_ROOM", 1)
	complete(c, "LIVING_ROOM", 2)
	complete(c, "PROCESSING_ROOM", 3)
	complete(c, "REFUSE_ROOM", 4)
	check(c.plan_room("VENTILATION_ROOM", 5), "Could not queue excavation")
	c.brood = [{"id": 1, "stage": 1, "age": 0.0}]
	c.next_brood_id = 2
	c.raw_protein = 4
	c.waste = 2
	check(c.set_work_priority("guarding", 2), "Could not raise guard priority")
	c.tick_workers()
	var counts := c.role_counts()
	for role in Colony.WORK_ROLES:
		check(int(counts[role]) > 0, "Normal colony starved a live role: " + role)
	check(int(counts.digging) <= 2 and int(counts.guarding) == 2, "Specialist limits were ignored")
	check(c.expedition_size == 0, "Nest guarding dispatched an unrequested expedition")
	check(c.workers == 12 and c.agents.size() == 12, "Assignment created or removed workers")
	restore(c, "balanced in-flight jobs")
	check(not c.set_work_priority("unknown", 1) and not c.set_work_priority("digging", 3), "Invalid priority accepted")
	check(c.set_work_priority("foraging", 0) and not c.gather_priority, "Foraging Off did not update legacy toggle")
	check(c.set_work_priority("foraging", 2) and c.gather_priority and c.work_priority("foraging") == 2, "Foraging High did not resume supplies")

func care_and_priority_changes() -> void:
	var c := fixture(6)
	complete(c, "NURSERY_ROOM", 0)
	c.brood = [{"id": 1, "stage": 1, "age": 0.0}]
	c.next_brood_id = 2
	disable(c)
	c.set_work_priority("nursing", 1)
	c.tick_workers()
	check(c.role_counts().nursing == 1, "Normal care did not reserve one nurse")
	c.set_work_priority("nursing", 2)
	c.tick_workers()
	check(c.role_counts().nursing == 2, "High care did not allocate a second nurse")
	check(c.active_nurses() == 0 and c.brood_care_bonus() == 0, "Care bonus started before physical arrival")
	c = restore(c, "nurse travel")
	var saw_care := false
	for i in 160:
		c.tick_workers()
		saw_care = saw_care or c.active_nurses() > 0
	check(saw_care and c.brood_care_bonus() <= 0.100001, "Arrived nurses never cared or exceeded bonus cap")
	c.set_work_priority("nursing", 0)
	for i in 100:
		c.tick_workers()
	check(c.role_counts().idle == c.workers, "All-Off left workers in repeating jobs")
	var before := c.food
	for i in 30:
		c.tick_workers()
	check(c.food == before and c.delivered == 0, "Idle work generated free food")
	c.set_work_priority("nursing", 1)
	c.tick_workers()
	check(c.request_removal(0), "Could not close occupied nursery")
	restore(c, "nursery closure with care workers")

func material_and_handling() -> void:
	var c := fixture(1)
	complete(c, "PROCESSING_ROOM", 0)
	var food_before := c.food
	disable(c)
	var agent: Dictionary = c.agents[0]
	agent.phase = "return"
	agent.slot = 0
	agent.cargo = 2
	agent.cargo_kind = "protein"
	agent.travel = 0.01
	c = restore(c, "loaded recalled protein carrier")
	for i in 20:
		c.tick_workers()
	check(c.raw_protein == 2 and c.agents[0].cargo == 0 and c.food == food_before, "Foraging Off lost protein or converted cargo directly to food")
	c.raw_protein = 4
	c.set_work_priority("processing", 2)
	c.tick_workers()
	check(c.agents[0].phase == "processing" and c.agents[0].processing_amount == 2, "Handling did not reserve an actual batch")
	c.set_work_priority("processing", 0)
	c = restore(c, "reserved processing after priority Off")
	for i in 160:
		c.tick_workers()
	check(c.food == food_before + 2.0 and c.protein_food == 2 and c.raw_protein == 2 and c.agents[0].processing_amount == 0, "Priority change lost, duplicated or repeated reserved protein")
	var cleaner := fixture(1)
	complete(cleaner, "REFUSE_ROOM", 0)
	disable(cleaner)
	cleaner.waste = 4
	cleaner.set_work_priority("processing", 2)
	cleaner.tick_workers()
	var timer: float = cleaner.agents[0].timer
	cleaner.set_work_priority("processing", 0)
	check(cleaner.agents[0].timer == timer and cleaner.waste == 4, "Off reset cleanup or disposed of waste before arrival")
	cleaner = restore(cleaner, "cleaner priority Off during approach")
	for i in 160:
		cleaner.tick_workers()
	check(cleaner.waste == 3 and cleaner.agents[0].phase == "idle", "Off lost or repeated the active cleanup task")
	var stock := fixture(4)
	complete(stock, "PANTRY_ROOM", 0)
	disable(stock)
	stock.set_work_priority("processing", 1)
	var food := stock.food
	stock.tick_workers()
	check(stock.role_counts().processing == 1 and stock.agents[0].phase == "tending_stock", "Pantry supplies never received a visible handling task")
	for i in 160:
		stock.tick_workers()
	check(stock.food == food and stock.delivered == 0 and stock.protein_food == 0, "Sorting generated artificial income")
	check(stock.request_removal(0), "Could not remove staffed pantry")
	restore(stock, "removed pantry handling")

func guards_and_migration() -> void:
	var c := fixture(6)
	disable(c)
	c.set_work_priority("guarding", 2)
	c.tick_workers()
	check(c.role_counts().guarding == 2 and c.expedition_size == 0, "High guard priority did not create two local guards")
	check(c.agents[0].task_delay > 0, "Guard skipped travel to its post")
	c = restore(c, "guard travel")
	check(c.dispatch_expedition(), "Explicit expedition could not recruit free guards")
	check(c.expedition_size == 3, "Explicit dispatch changed group size")
	var old := fixture(1).snapshot()
	old.version = 9
	old.erase("work_priorities")
	old.erase("stock_tended_at")
	for worker in old.agents:
		worker.erase("task_delay")
	write_data(old)
	var migrated := Colony.new()
	check(migrated.load_game("user://priorities.json"), "v9 colony did not migrate")
	check(migrated.work_priority("nursing") == 1 and migrated.work_priority("guarding") == 0, "Migration did not restore safe defaults")
	for corruption in ["priority", "delay", "station"]:
		var broken := migrated.snapshot()
		match corruption:
			"priority": broken.work_priorities.nursing = 3
			"delay": broken.agents[0].task_delay = -1
			"station": broken.agents[0].phase = "tending_stock"
		write_data(broken)
		check(not Colony.new().load_game("user://priorities.json"), "Malformed state accepted: " + corruption)

func _initialize() -> void:
	balanced_assignment()
	care_and_priority_changes()
	material_and_handling()
	guards_and_migration()
	if failures == 0:
		print("PASS: balanced saved priorities, physical care and guard travel, safe job changes, recalled protein and reserved batches, sorting without income, v10 migration and malformed rejection")
	quit(0 if failures == 0 else 1)
