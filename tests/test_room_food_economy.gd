extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func fixture() -> Colony:
	var colony := Colony.new()
	colony.chamber_ready = true
	colony.founding_elapsed = Colony.FOUNDING_DURATION
	colony.founding_progress = 1.0
	colony.workers = colony.population_capacity()
	colony.sync_agents()
	for role in Colony.WORK_ROLES:
		colony.set_work_priority(role, 0)
	colony.food = 20.0
	colony.protein_food = 5.0
	colony.plant_food = {"seed": 5.0, "leaf": 6.0, "berry": 4.0}
	return colony

func ingredients(colony: Colony) -> Dictionary:
	var stock := colony.plant_food_stocks()
	stock["protein"] = colony.protein_food
	return stock

func check_tiers() -> void:
	var tiers := {
		"REFUSE_ROOM": Vector2(2, 0.6),
		"PROCESSING_ROOM": Vector2(4, 1.2),
		"VENTILATION_ROOM": Vector2(4, 1.2),
		"GUARD_ROOM": Vector2(4, 1.2),
		"REARING_ROOM": Vector2(6, 1.8),
		"MINE_ROOM": Vector2(6, 1.8),
	}
	for kind in Colony.ROOM_TYPES + [Colony.ROOT_HOLLOW]:
		var tier: Vector2 = tiers.get(kind, Vector2.ZERO)
		check(is_equal_approx(Colony.room_food_cost(kind), tier.x) and is_equal_approx(Colony.room_food_upkeep(kind), tier.y),
			"Unexpected food economy tier for " + kind)

func check_plan_and_refund() -> void:
	var colony := fixture()
	var point := Vector2(-140, 620)
	var kind := "PROCESSING_ROOM"
	colony.food = 3.0
	colony.protein_food = 0.0
	colony.plant_food = {"seed": 3.0}
	var before := colony.snapshot(false)
	check(colony.placement_error(kind, point) == "food", "Preview did not report insufficient food")
	check(colony.plan_room_at(kind, point) == -1 and not colony.plan_room(kind, 0), "A placement route accepted unaffordable food")
	check(colony.snapshot(false) == before, "Failed placement mutated colony stock or plans")

	colony = fixture()
	before = colony.snapshot(false)
	var starting_stock := ingredients(colony)
	check(colony.placement_error(kind, point) == "" and colony.snapshot(false) == before, "Preview charged for a valid plan")
	var slot := colony.plan_room_at(kind, point)
	check(slot >= 0, "Could not plan a processing room by world position")
	if slot < 0:
		return
	var reserved_stock := ingredients(colony)
	check(is_equal_approx(colony.food, 16.0) and colony.fungus == int(before.fungus) - colony.room_fungus_cost(kind),
		"Confirmed plan did not charge food and fungus exactly once")
	for ingredient in starting_stock:
		check(is_equal_approx(float(reserved_stock[ingredient]), 0.8 * float(starting_stock[ingredient])),
			"Confirmed plan took the wrong share of " + ingredient)
	before = colony.snapshot(false)
	check(colony.plan_room_at(kind, point) == -1 and colony.snapshot(false) == before, "Duplicate placement charged a second time")

	colony.room_at(slot).progress = 0.25
	var result := ColonyBackup.decode(ColonyBackup.encode(colony, true, 0.0))
	check(result.ok, "Current save containing a partial reservation could not reload")
	if not result.ok:
		return
	var restored: Colony = result.candidate
	check(restored.request_removal(slot) and is_equal_approx(restored.food, 19.0), "Partial cancellation did not refund three of four food")
	var refunded_stock := ingredients(restored)
	for ingredient in starting_stock:
		var expected := lerpf(float(reserved_stock[ingredient]), float(starting_stock[ingredient]), 0.75)
		check(is_equal_approx(float(refunded_stock[ingredient]), expected), "Partial refund changed the reserved ingredient " + ingredient)
	check(not restored.request_removal(slot) and is_equal_approx(restored.food, 19.0), "Cancelling a partial plan twice duplicated its refund")

func check_upkeep_and_legacy_save() -> void:
	var colony := fixture()
	var base_upkeep := colony.food_upkeep()
	colony.food = 2.0
	colony.plant_food = {"berry": 1.0}
	colony.protein_food = 1.0
	check(colony.plan_room("REFUSE_ROOM", 0) and is_zero_approx(colony.food), "A room could not reserve the exact available food")
	check(colony.request_removal(0) and is_equal_approx(colony.food, 2.0) and is_equal_approx(colony.protein_food, 1.0)
		and is_equal_approx(float(colony.plant_food.get("berry", 0.0)), 1.0), "Cancelling untouched work did not refund all reserved ingredients")
	colony = fixture()
	check(colony.plan_room("REFUSE_ROOM", 0) and is_equal_approx(colony.food, 18.0), "Fixed-slot route did not charge the refuse-room food price")
	if colony.room_at(0).is_empty():
		return
	check(is_equal_approx(colony.food_upkeep(), base_upkeep), "An unfinished room charged upkeep")
	colony.room_at(0).progress = 1.0
	check(is_equal_approx(colony.food_upkeep(), base_upkeep + 0.6 / 60.0), "A completed refuse room did not increase upkeep per simulation second")
	var before := colony.food
	colony.advance(2.0)
	check(is_equal_approx(colony.food, before - (base_upkeep + 0.6 / 60.0) * 2.0), "Advancing the simulation did not debit room upkeep")
	before = colony.food
	check(colony.request_removal(0) and is_equal_approx(colony.food_upkeep(), base_upkeep) and is_equal_approx(colony.food, before),
		"Completed removal refunded food or continued to charge upkeep")
	check(not colony.request_removal(0) and is_equal_approx(colony.food, before), "Repeated removal refunded a completed plan")

	var old_save := fixture().snapshot(false)
	old_save.version = 20
	old_save.rooms = [
		{"kind": "REARING_ROOM", "slot": 0, "parent": -1, "progress": 0.5},
		{"kind": "VENTILATION_ROOM", "slot": 1, "parent": -1, "progress": 1.0},
	]
	var result := ColonyBackup.decode(JSON.stringify(old_save))
	check(result.ok, "Version 20 save containing existing rooms could not load")
	if not result.ok:
		return
	var restored: Colony = result.candidate
	check(is_equal_approx(restored.food, 20.0) and is_equal_approx(restored.food_upkeep(), base_upkeep + 1.2 / 60.0),
		"Legacy load charged upfront food or omitted completed-room upkeep")
	check(restored.request_removal(0) and is_equal_approx(restored.food, 20.0), "Cancelling a legacy room refunded food it never reserved")

func _initialize() -> void:
	check_tiers()
	check_plan_and_refund()
	check_upkeep_and_legacy_save()
	if failures == 0:
		print("PASS: room food tiers, confirmation, ingredient refunds, upkeep and legacy migration")
	quit(failures)
