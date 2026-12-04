extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func disable(c: Colony) -> void:
	for role in Colony.WORK_ROLES:
		c.set_work_priority(role,0)

func fixture(count: int = 4) -> Colony:
	var c := Colony.new()
	c.chamber_ready = true
	c.founding_elapsed = Colony.FOUNDING_DURATION
	c.founding_progress = 1.0
	c.workers = count
	c.food = 30.0
	c.away_mode = true
	c.sync_agents()
	disable(c)
	return c

func room(c: Colony, kind: String, slot: int) -> void:
	check(c.plan_room(kind,slot),"Quest fixture could not plan "+kind)
	if not c.room_at(slot).is_empty():
		c.room_at(slot).progress = 1.0

func write_data(data: Dictionary, name: String = "quest_save.json") -> void:
	var file := FileAccess.open("user://"+name,FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"",true,true));file.close()

func restored(c: Colony, label: String) -> Colony:
	check(c.save_game("user://quest_save.json") == OK,"Cannot save "+label)
	var loaded := Colony.new()
	check(loaded.load_game("user://quest_save.json"),"Cannot restore "+label)
	check(loaded.quest_progress == c.quest_progress and loaded.quest_claimed == c.quest_claimed and loaded.fungus == c.fungus and loaded.fungus_harvested == c.fungus_harvested,"Quest state or wallet changed on "+label)
	return loaded

func claim(c: Colony, expected: String) -> void:
	var quest := c.quest_status()
	var wallet := c.fungus
	check(quest.id == expected and quest.completed and quest.can_claim,"Wrong/incomplete guiding quest: "+expected)
	check(c.claim_quest() and c.fungus == wallet+int(quest.reward),"Claim did not award its exact fungus: "+expected)
	check(c.quest_claimed == int(quest.index)+1,"Claim did not advance once: "+expected)

func found_and_deliver() -> Colony:
	var c := Colony.new()
	c.away_mode = true
	check(c.quest_status().id == "safe_chamber" and not c.claim_quest() and c.fungus == 12,"Unfinished founding gave a reward")
	c.advance(Colony.FOUNDING_DURATION)
	var before := c.fungus
	check(c.quest_status().completed and c.fungus == before,"Observing a completed guide auto-claimed currency")
	claim(c,"safe_chamber")
	check(not c.claim_quest(),"Repeated founding claim produced another reward")
	# Let an actual egg develop; no adult or completion flag is injected.
	c.advance(40.0)
	check(c.workers > 0,"First worker never developed")
	claim(c,"first_worker")
	disable(c)
	c.set_work_priority("foraging",2)
	c.food = 5.0
	for i in 600:
		c.tick_workers()
		if c.delivered >= 4:
			break
	check(c.delivered >= 4,"Guide never saw food physically delivered home")
	claim(c,"first_delivery")
	check(c.fungus_harvested == 0 and c.quest_progress[7] == 0,"Quest currency was counted as farm produce")
	return restored(c,"real founding/birth/delivery claims")

func garden_and_history(c: Colony) -> void:
	disable(c)
	room(c,"NURSERY_ROOM",0)
	room(c,"PANTRY_ROOM",1)
	room(c,"LIVING_ROOM",2)
	room(c,"FUNGUS_FARM",3)
	room(c,"REARING_ROOM",4)
	# Later achievements are remembered before their turn in the guide.
	check(c.quest_list()[8].completed,"An early rearing hall was not remembered")
	claim(c,"nursery")
	claim(c,"pantry")
	claim(c,"living")
	claim(c,"garden")
	c.food = 30
	c.fungus = 0
	c.brood.clear()
	for ant in c.agents:
		ant.phase = "idle"
		ant.cargo = 0.0
	c.set_assignment_mode(true)
	check(c.assign_agent_to_room(int(c.agents[0].id),3),"Cannot assign the actual gardener")
	var food_before := c.food
	for i in 1000:
		c.tick_workers()
		if c.fungus_harvested >= 3:
			break
	check(c.fungus_harvested == 3 and c.fungus == 3,"Farm harvest quest did not use three real outputs")
	check(is_equal_approx(food_before-c.food,6),"Three garden batches did not consume six plant food")
	claim(c,"harvest")
	check(c.fungus_harvested == 3,"Claiming a harvest reward grew extra fake produce")
	claim(c,"rearing")
	check(not c.quest_status().completed,"A rearing hall alone completed the adult Miner objective")
	c.agents[0].caste = "miner"
	claim(c,"first_miner")
	# Losing workers or a completed room never erases earlier achievements.
	c.agents[0].caste = "worker"
	check(c.request_removal(4),"Cannot prepare removed rearing achievement")
	check(c.quest_list()[8].claimed and c.quest_list()[8].completed and c.quest_list()[9].completed,"Past achievements were undone by room removal or caste loss")
	c.workers = 25
	c.sync_agents()
	claim(c,"thriving")
	c.workers = 50
	c.sync_agents()
	claim(c,"rooted")
	check(c.quest_status().id == "woodland_colony" and c.quest_status().progress == 50 and not c.claim_quest(),"The extended 150-adult goal skipped growth")
	c.workers = Colony.MAX_POPULATION
	c.sync_agents()
	var final_reward := int(c.quest_status().reward)
	var wallet := c.fungus
	claim(c,"woodland_colony")
	check(c.quest_status().all_claimed and not c.claim_quest() and c.fungus == wallet+final_reward,"Final quest can be claimed again")
	var total := 0
	for entry in c.quest_list():
		check(entry.claimed and entry.completed,"Final guide history lost a completed quest")
		total += int(entry.reward)
	check(total == 26,"Guide reward budget changed unexpectedly")
	var round := restored(c,"all claimed achievements and 150 adults")
	check(round.quest_status().all_claimed and not round.claim_quest(),"Reload replayed finished quest rewards")

func migration_and_validation() -> void:
	var c := fixture()
	room(c,"NURSERY_ROOM",0)
	var legacy := c.snapshot()
	legacy.version = 15
	legacy.erase("quest_progress")
	legacy.erase("quest_claimed")
	legacy.erase("fungus_harvested")
	write_data(legacy)
	var loaded := Colony.new()
	check(loaded.load_game("user://quest_save.json"),"v15 colony did not migrate to quests")
	check(loaded.fungus == c.fungus and loaded.quest_claimed == 0 and loaded.quest_progress[3] == 1,"Migration auto-paid rewards or lost existing achievements")
	claim(loaded,"safe_chamber")
	claim(loaded,"first_worker")
	var stable := loaded.snapshot()
	for corruption in ["missing","length","negative","fraction","excess","claim_prefix","harvest","claim_bound"]:
		var bad := stable.duplicate(true)
		match corruption:
			"missing": bad.erase("quest_progress")
			"length": bad.quest_progress.pop_back()
			"negative": bad.quest_progress[2] = -1
			"fraction": bad.quest_progress[2] = 0.5
			"excess": bad.quest_progress[2] = 5
			"claim_prefix": bad.quest_claimed = 3
			"harvest": bad.fungus_harvested = -1
			"claim_bound": bad.quest_claimed = 14
		write_data(bad)
		check(not loaded.load_game("user://quest_save.json") and loaded.snapshot() == stable,"Malformed quest ledger mutated state: "+corruption)
	loaded.fungus = Colony.MAX_FUNGUS
	loaded.delivered = 4
	var index := loaded.quest_claimed
	check(loaded.quest_status().completed and not loaded.claim_quest() and loaded.quest_claimed == index,"Overflowing reward was lost or partly claimed")
	loaded.fungus -= 2
	claim(loaded,"first_delivery")
	check(loaded.fungus == Colony.MAX_FUNGUS,"Deferred full-wallet reward did not credit exactly")

func _initialize() -> void:
	var c := found_and_deliver()
	garden_and_history(c)
	migration_and_validation()
	if failures == 0:
		print("PASS: real founding, birth, delivery and farm milestones; durable guided achievements; exactly-once bounded rewards; 150-adult final goal; strict v16 ledger saves and safe v15 migration")
	quit(0 if failures == 0 else 1)
