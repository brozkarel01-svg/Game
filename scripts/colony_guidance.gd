class_name ColonyGuidance
extends RefCounted

# A presentation model for the existing quest guide. It never assigns work,
# changes priorities, advances time or claims a reward. quest_status() retains
# the game's existing observation of already achieved milestones.
static func describe(colony: Colony, paused: bool = false) -> Dictionary:
	var quest := colony.quest_status()
	var result := {
		"quest_id": str(quest.id), "title_key": str(quest.title_key),
		"body_key": str(quest.body_key), "progress": int(quest.progress),
		"target": int(quest.target), "reward": int(quest.get("reward", 0)),
		"completed": bool(quest.completed), "can_claim": bool(quest.can_claim),
		"all_claimed": bool(quest.all_claimed), "text_key": "GUIDANCE_NEXT_STEP",
		"values": [], "action": "quest", "action_text_key": "", "source_id": -1
	}
	if paused:
		return _reason(result, "GUIDANCE_PAUSED", "resume", "RESUME")
	if quest.all_claimed:
		return _reason(result, "GUIDANCE_PATH_COMPLETE", "quests", "GUIDANCE_QUESTS_ACTION")
	if quest.completed:
		return _reason(result, "GUIDANCE_REWARD_READY" if quest.can_claim else "QUEST_WALLET_FULL", "quests", "GUIDANCE_QUESTS_ACTION")
	if not colony.chamber_ready:
		return _reason(result, "GUIDANCE_FOUNDING")
	if colony.workers == 0:
		if not colony.brood.is_empty():
			return _reason(result, "GUIDANCE_FIRST_BROOD")
		if colony.food < colony.brood_caste_cost(colony.selected_brood_caste):
			return _reason(result, "GUIDANCE_NO_WORKERS_FOOD", "food", "GUIDANCE_FOOD_ACTION")
		return _reason(result, "GUIDANCE_WAIT_EGG")
	if quest.id == "first_delivery" or colony.food_warning():
		return _food_reason(colony, result)
	# A planned required room is already in the queue; do not tell the player
	# to place another copy while its workers are still travelling or digging.
	var definition: Dictionary = Colony.QUESTS[int(quest.index)]
	var required_room := str(definition.get("room", ""))
	for room in colony.rooms:
		if required_room == "" or room.kind != required_room or Colony.is_removing(room) or room.progress >= 1:
			continue
		if colony.work_priority("digging") == 0:
			return _reason(result, "GUIDANCE_DIGGING_OFF", "foraging", "GUIDANCE_WORK_ACTION")
		var job := colony.active_job()
		if not job.is_empty() and job.type == "room" and int(job.slot) == int(room.slot):
			var approaching := false
			for ant in colony.agents:
				approaching = approaching or (ant.phase == "digging" and int(ant.get("work_job", -1)) == colony.work_key() and float(ant.get("work_delay", 0)) > 0)
			if approaching or colony.excavation_power() > 0:
				return _reason(result, "GUIDANCE_BUILDING", "foraging", "GUIDANCE_WORK_ACTION")
		return _reason(result, "GUIDANCE_BUILD_QUEUED", "foraging", "GUIDANCE_WORK_ACTION")
	if str(definition.metric) == "workers" and colony.population_capacity() >= int(quest.target) and not colony.brood.is_empty():
		return _reason(result, "GUIDANCE_BROOD_GROWING")
	if quest.id == "first_miner":
		for item in colony.brood:
			if item.get("caste", "worker") == "miner":
				return _reason(result, "GUIDANCE_BROOD_GROWING")
	if quest.id == "harvest":
		for ant in colony.agents:
			if ant.phase == "farming":
				return _reason(result, "GUIDANCE_FARMING")
	return result

static func _reason(result: Dictionary, key: String, action: String = "", action_key: String = "") -> Dictionary:
	result.text_key = key
	if action != "":
		result.action = action
		result.action_text_key = action_key
	return result

static func _manual_supplier(colony: Colony, ant: Dictionary) -> bool:
	if not colony.assignment_manual or ant.get("expedition", false):
		return false
	var slot := int(ant.get("assigned_room", -1))
	return slot >= 0 and colony.room_is_open(slot) and colony.room_at(slot).kind == "PANTRY_ROOM"

static func _food_reason(colony: Colony, result: Dictionary) -> Dictionary:
	# Match the scheduler's quarter-unit free-space threshold. Existing cargo
	# is not discarded when a store is full; it waits to be unloaded.
	if colony.food_capacity() - colony.food <= 0.25:
		return _reason(result, "GUIDANCE_FOOD_CAPACITY", "food", "GUIDANCE_FOOD_ACTION")
	var manual_supplier := false
	var pickup := false
	var busy := false
	var processing := false
	for ant in colony.agents:
		var manual := _manual_supplier(colony, ant)
		manual_supplier = manual_supplier or manual
		busy = busy or ant.phase != "idle"
		if ant.get("expedition", false):
			continue
		if ant.phase in ["return", "deliver"] and float(ant.cargo) > 0:
			return _reason(result, "GUIDANCE_DELIVERY", "food", "GUIDANCE_FOOD_ACTION")
		# Rest is future-only. A previously launched pickup still proceeds, but
		# automatic Foraging Off or sheltering really does recall that worker.
		if ant.phase in ["outbound", "collect"] and ant.get("cargo_kind", "plant") == "plant" and not colony.sheltering():
			pickup = pickup or colony.work_priority("foraging") > 0 or (manual and int(ant.slot) == int(ant.assigned_room))
		processing = processing or (ant.phase == "processing" and float(ant.get("processing_amount", 0)) > 0)
	if pickup:
		return _reason(result, "GUIDANCE_COLLECTING", "foraging", "QUEST_ACTION_FORAGING")
	if processing:
		return _reason(result, "GUIDANCE_PROCESSING", "food", "GUIDANCE_FOOD_ACTION")
	if colony.sheltering():
		return _reason(result, "GUIDANCE_SHELTERING", "foraging", "QUEST_ACTION_FORAGING")
	if colony.work_priority("foraging") == 0 and not manual_supplier:
		return _reason(result, "GUIDANCE_FORAGING_OFF", "foraging", "QUEST_ACTION_FORAGING")
	var allowed := 0
	var stock := 0.0
	var rest_source := -1
	var rest_stock := -1.0
	var recovering_source := -1
	var recovery := INF
	for site in colony.surface_sites:
		if not colony.surface_site_visible(int(site.id)):
			continue
		if int(site.get("priority", 1)) == 0:
			if float(site.remaining) > rest_stock:
				rest_stock = float(site.remaining)
				rest_source = int(site.id)
			continue
		allowed += 1
		stock += float(site.remaining)
		if float(site.regrow_clock) < recovery:
			recovery = float(site.regrow_clock)
			recovering_source = int(site.id)
	if allowed == 0:
		result.source_id = rest_source
		return _reason(result, "GUIDANCE_ALL_REST", "surface", "GUIDANCE_SOURCE_ACTION")
	if stock <= 0:
		result.source_id = recovering_source
		return _reason(result, "GUIDANCE_DEPLETED", "surface", "GUIDANCE_SOURCE_ACTION")
	if busy:
		return _reason(result, "GUIDANCE_BUSY", "foraging", "GUIDANCE_WORK_ACTION")
	return _reason(result, "GUIDANCE_WAIT_SUPPLY", "foraging", "QUEST_ACTION_FORAGING")
