class_name Colony
extends RefCounted

signal before_tick

# Fixed-step simulation, independent of rendering and real-world time.
const STEP := 0.25
const BASE_TEMPO := 0.25
const STAGES := ["egg", "larva", "pupa"]
const DURATIONS := [8.0, 12.0, 10.0]
const CASTES := ["worker", "nurse", "soldier", "digger", "carrier", "miner"]
const CASTE_COSTS := {"worker": 2.0, "nurse": 3.0, "soldier": 4.0, "digger": 3.0, "carrier": 3.0, "miner": 4.0}
const CASTE_DURATIONS := {"worker": [8.0, 12.0, 10.0], "nurse": [8.0, 12.0, 11.0], "soldier": [8.0, 15.0, 14.0], "digger": [8.0, 13.0, 11.0], "carrier": [8.0, 12.0, 12.0], "miner": [8.0, 15.0, 14.0]}
var selected_brood_caste := "worker"
const SAVE_PATH := "user://colony.json"
const SAVE_VERSION := 23
const FOUNDING_APPROACH_DURATION := 3.0
const FOUNDING_TUNNEL_DURATION := 9.0
const FOUNDING_CHAMBER_DURATION := 8.0
const FOUNDING_SETTLE_DURATION := 2.0
const FOUNDING_DURATION := FOUNDING_APPROACH_DURATION + FOUNDING_TUNNEL_DURATION + FOUNDING_CHAMBER_DURATION + FOUNDING_SETTLE_DURATION
var elapsed := 0.0
var food := 18.0
const PLANT_FOOD_KINDS := ["seed", "leaf", "berry", "fruit"]
var plant_food := {}
var workers := 0
var brood: Array = []
var chamber_ready := false
var founding_progress := 0.0
var founding_elapsed := 0.0
var lay_clock := 0.0
const LAY_INTERVAL := 9.0
const NURSERY_LAY_BONUS := 0.4
const MAX_LAYING_NURSERIES := 3
var gather_priority := true
const WORK_ROLES := ["digging", "foraging", "nursing", "processing", "guarding"]
var work_priorities: Dictionary = {"digging": 1, "foraging": 1, "nursing": 1, "processing": 1, "guarding": 0}
var stock_tended_at := -30.0
var departure_clock := 0.0
const DEPARTURE_INTERVAL := 0.5
var _assignment_counts: Dictionary = {}
var _supply_cache: Dictionary = {}
var _phase_tally: Dictionary = {}
var _limit_cache: Dictionary = {}
var _no_plant_care := false
var accumulator := 0.0
const ROOM_TYPES := ["NURSERY_ROOM", "PANTRY_ROOM", "LIVING_ROOM", "PROCESSING_ROOM", "VENTILATION_ROOM", "REFUSE_ROOM", "REARING_ROOM", "GUARD_ROOM", "MINE_ROOM", "FUNGUS_FARM"]
const DAMP_FARM_SPEED := 1.25
const ROOT_HOLLOW := "ROOT_HOLLOW"
const ROOT_HOLLOW_CENTER := Vector2(490, 363)
const ROOT_SEED_CACHE_ID := 64
const ROOT_SEED_AMOUNT := 8.0
const ROOT_SEED_PATCH := {"id": ROOT_SEED_CACHE_ID, "kind": "seed", "x": ROOT_HOLLOW_CENTER.x, "y": ROOT_HOLLOW_CENTER.y, "remaining": ROOT_SEED_AMOUNT, "discovered": false, "access_slot": -1, "access_path": []}
const MAX_ROOMS := 64
const MAX_POPULATION := 150
const QUESTS := [
	{"id":"safe_chamber", "metric":"founding", "target":1, "reward":1},
	{"id":"first_worker", "metric":"workers", "target":1, "reward":1},
	{"id":"first_delivery", "metric":"delivered", "target":4, "reward":2},
	{"id":"nursery", "metric":"room", "room":"NURSERY_ROOM", "target":1, "reward":2},
	{"id":"pantry", "metric":"room", "room":"PANTRY_ROOM", "target":1, "reward":2},
	{"id":"living", "metric":"room", "room":"LIVING_ROOM", "target":1, "reward":2},
	{"id":"garden", "metric":"room", "room":"FUNGUS_FARM", "target":1, "reward":1},
	{"id":"harvest", "metric":"harvested", "target":3, "reward":2},
	{"id":"rearing", "metric":"room", "room":"REARING_ROOM", "target":1, "reward":2},
	{"id":"first_miner", "metric":"miner", "target":1, "reward":2},
	{"id":"thriving", "metric":"workers", "target":25, "reward":2},
	{"id":"rooted", "metric":"workers", "target":50, "reward":3},
	{"id":"woodland_colony", "metric":"workers", "target":150, "reward":4}]
var quest_progress: Array = [0,0,0,0,0,0,0,0,0,0,0,0,0]
var quest_claimed := 0
var fungus_harvested := 0
const MAX_ROOM_ID := 128
const CONNECTION_JOB_BASE := 1000
const QUEEN_CONNECTION_JOB_BASE := 100000
var assignment_manual := false
var clay_stock := 0.0
var lining_spent := 0.0
const DEFAULT_RESOURCE_PATCHES := [
	{"id": 0, "kind": "clay", "x": -140.0, "y": 620.0, "remaining": 36.0, "discovered": false, "access_slot": -1, "access_path": []},
	{"id": 1, "kind": "protein", "x": 670.0, "y": 780.0, "remaining": 24.0, "discovered": false, "access_slot": -1, "access_path": []},
	{"id": 2, "kind": "clay", "x": 50.0, "y": 1100.0, "remaining": 48.0, "discovered": false, "access_slot": -1, "access_path": []},
	{"id": 3, "kind": "protein", "x": 1140.0, "y": 680.0, "remaining": 30.0, "discovered": false, "access_slot": -1, "access_path": []},
	{"id": 4, "kind": "clay", "x": -600.0, "y": 900.0, "remaining": 54.0, "discovered": false, "access_slot": -1, "access_path": []},
	ROOT_SEED_PATCH]
var resource_patches: Array = DEFAULT_RESOURCE_PATCHES.duplicate(true)
var rooms: Array = []
var connections: Array = []
var _topology_revision := 0
var _topology_signature := ""
var _topology_frozen := false
var _access_cache: Dictionary = {}
var _segment_cache: Dictionary = {}
var _rock_face_job := -1
var _rock_face_progress := -1.0
var _rock_face_result := false
var _rock_face_point := Vector2.ZERO
var _resource_scan_revision := -1
var _resource_scan_signature := ""
var topology_revision: int:
	get:
		refresh_topology()
		return _topology_revision
var agents: Array = []
var next_agent_id := 1
var next_brood_id := 1
var carcass_remaining := 0.0
var carcass_position := Vector2.ZERO
var carcass_cycle := -1
var pending_carcasses: Array = []
var carcass_haul: Dictionary = {}
var carcasses_delivered := 0
var bounty_claimed := false
const HAUL_MIN_ANTS := 2
const HAUL_TEAM_SIZE := 3
const HAUL_SPEED := 14.0
var raw_protein := 0.0
var protein_food := 0.0
var waste := 0.0
const RAIN_SEED_SITE_ID := 6
const RAIN_SEED_POSITION := Vector2(545, 255)
const RAIN_SEED_AMOUNT := 12.0
const RAIN_SEED_DURATION := 60.0
const DEFAULT_SURFACE_SITES := [
	{"id":0,"kind":"seed","x":429.0,"y":250.0,"remaining":18.0,"capacity":18.0,"regrow_clock":0.0,"priority":1},
	{"id":1,"kind":"leaf","x":170.0,"y":249.0,"remaining":14.0,"capacity":14.0,"regrow_clock":0.0,"priority":1},
	{"id":2,"kind":"berry","x":680.0,"y":249.0,"remaining":10.0,"capacity":10.0,"regrow_clock":0.0,"priority":1},
	{"id":3,"kind":"seed","x":-230.0,"y":249.0,"remaining":8.0,"capacity":8.0,"regrow_clock":0.0,"priority":1},
	{"id":4,"kind":"leaf","x":-700.0,"y":249.0,"remaining":6.0,"capacity":6.0,"regrow_clock":0.0,"priority":1},
	{"id":5,"kind":"fruit","x":1070.0,"y":249.0,"remaining":4.0,"capacity":4.0,"regrow_clock":0.0,"priority":1},
	{"id":RAIN_SEED_SITE_ID,"kind":"seed","x":RAIN_SEED_POSITION.x,"y":RAIN_SEED_POSITION.y,"remaining":0.0,"capacity":RAIN_SEED_AMOUNT,"regrow_clock":0.0,"priority":1}]
const SITE_REGROW_DELAY := 75.0
const PLANT_CARE_TIME := 3.0
const PLANT_CARE_BONUS := 8.0
const PLANT_CARERS_PER_SITE := 6
const PLANT_CARE_RESERVE := 3
const SITE_REGROW_AMOUNT := 12.0
const PROCESSING_PLACES := 2
const FOOD_STORE_KEEP := 1.25
var surface_sites: Array = DEFAULT_SURFACE_SITES.duplicate(true)
var surface_food: float:
	get:
		var total := 0.0
		for site in surface_sites:
			total += float(site.remaining)
		return total
	set(value):
		var left := clampf(value, 0, 60)
		for site in surface_sites:
			if int(site.id) == RAIN_SEED_SITE_ID:
				continue
			site.remaining = minf(left, float(site.capacity))
			left -= float(site.remaining)
			site.regrow_clock = SITE_REGROW_DELAY if site.remaining <= 0 else 0.0
const MAX_FUNGUS := 9999
const ROOM_FUNGUS_COSTS := {"NURSERY_ROOM":2,"PANTRY_ROOM":2,"LIVING_ROOM":3,"PROCESSING_ROOM":3,"VENTILATION_ROOM":3,"REFUSE_ROOM":2,"REARING_ROOM":4,"GUARD_ROOM":3,"MINE_ROOM":3,"FUNGUS_FARM":0}
const ROOM_FOOD_COSTS := {"REFUSE_ROOM": 2.0, "PROCESSING_ROOM": 4.0, "VENTILATION_ROOM": 4.0, "GUARD_ROOM": 4.0, "REARING_ROOM": 6.0, "MINE_ROOM": 6.0}
const ROOM_FOOD_PER_MINUTE := {"REFUSE_ROOM": 0.6, "PROCESSING_ROOM": 1.2, "VENTILATION_ROOM": 1.2, "GUARD_ROOM": 1.2, "REARING_ROOM": 1.8, "MINE_ROOM": 1.8}
var fungus := 12
var delivered := 0.0
# Excavation remains on the surface after a room is cancelled or backfilled.
var retired_excavation := 0.0
var spoil_pending := 0.0
const SPOIL_BATCH := 0.24
const SPOIL_PILE := Vector2(322, 261)
var lost_workers := 0
# The visit in which an ordinary exposed worker already died.
var attacked_cycle := -1
# The visit whose warning the player missed: nobody fights, dies or eats.
var harmless_cycle := -1
# Away progress is a bounded resource simulation, never a source of casualties.
var away_mode := false
var saved_at := 0.0
var saved_paused := false
var hunger_time := 0.0
var humidity := 0.55
var starvation_clock := 0.0
var contact_time := 0.0
var enemy_health := 24.0
var enemy_cycle := -1
var defeated_predators := 0
var expedition_size := 0
const RAIN_START := 180.0
const RAIN_INTERVAL := 180.0
const RAIN_WARNING := 15.0
const RAIN_DURATION := 25.0
const RAIN_SEED_START_AGE := RAIN_WARNING + RAIN_DURATION
const RAIN_SEED_END_AGE := RAIN_SEED_START_AGE + RAIN_SEED_DURATION
const HUNGER_GRACE := 120.0
const STARVATION_INTERVAL := 60.0
# Visitors with health can be fought; predators make surface workers shelter.
const DANGER_DURATION := 18.0
const ENCOUNTERS := {"spider": {"health": 24.0, "stay": DANGER_DURATION}, "hunter": {"health": 60.0, "stay": 30.0}, "beetle": {"health": 36.0, "stay": 18.0}, "windfall": {"health": 0.0, "stay": 18.0}}
const PREDATORS := ["spider", "hunter"]
# Varied visits before the first possible hunter, also in migrated colonies.
const VISITS_BEFORE_HUNTER := 3
const HUNTER_FUNGUS := 4
const MAX_VISIT_DELAY := 30
const BEETLE_APPETITE := 1.0
var encounter_seed := 0
# Visits before this one keep the original spider and timing (older saves).
var encounter_from := 1
var _visit_cache: Dictionary = {}
const CONTACT_GRACE := 3.5
const FIGHTER_DAMAGE := 2.0
const DANGER_START := 120.0
const DANGER_INTERVAL := 100.0
const DANGER_WARNING := 12.0

const SURFACE_FOOD := Vector2(429, 250)
const WALK_SPEED := 42.0

func _founding_time(at_time: float) -> float:
	if at_time < 0:
		return FOUNDING_DURATION if chamber_ready else founding_elapsed
	return clampf(at_time, 0.0, FOUNDING_DURATION)

# Preview time is the founding clock, independent of the colony's total age.
# Explicit preview arguments never change the running simulation.
func founding_phase(at_time: float = -1.0) -> String:
	var time := _founding_time(at_time)
	if time < FOUNDING_APPROACH_DURATION:
		return "approach"
	if time < FOUNDING_APPROACH_DURATION + FOUNDING_TUNNEL_DURATION:
		return "tunnel"
	if time < FOUNDING_APPROACH_DURATION + FOUNDING_TUNNEL_DURATION + FOUNDING_CHAMBER_DURATION:
		return "chamber"
	if time < FOUNDING_DURATION:
		return "settle"
	return "ready"

func founding_tunnel_progress(at_time: float = -1.0) -> float:
	return clampf((_founding_time(at_time) - FOUNDING_APPROACH_DURATION) / FOUNDING_TUNNEL_DURATION, 0.0, 1.0)

func founding_chamber_progress(at_time: float = -1.0) -> float:
	return clampf((_founding_time(at_time) - FOUNDING_APPROACH_DURATION - FOUNDING_TUNNEL_DURATION) / FOUNDING_CHAMBER_DURATION, 0.0, 1.0)

func rain_warning() -> bool:
	if elapsed < RAIN_START:
		return false
	return fposmod(elapsed - RAIN_START, RAIN_INTERVAL) < RAIN_WARNING

func rain_active() -> bool:
	if elapsed < RAIN_START:
		return false
	var age := fposmod(elapsed - RAIN_START, RAIN_INTERVAL)
	return age >= RAIN_WARNING and age < RAIN_SEED_START_AGE

static func _rain_seed_time_remaining(at_time: float) -> float:
	if at_time < RAIN_START:
		return 0.0
	var age := fposmod(at_time - RAIN_START, RAIN_INTERVAL)
	return maxf(0.0, RAIN_SEED_END_AGE - age) if age >= RAIN_SEED_START_AGE else 0.0

func rain_seed_time_remaining() -> float:
	return _rain_seed_time_remaining(elapsed)

func _tick_rain_seeds() -> void:
	if elapsed < RAIN_START:
		return
	var age := fposmod(elapsed - RAIN_START, RAIN_INTERVAL)
	# Each boundary is crossed by exactly one simulation tick, including after loading.
	if age >= RAIN_SEED_START_AGE and age < RAIN_SEED_START_AGE + STEP:
		surface_site_at(RAIN_SEED_SITE_ID).remaining = RAIN_SEED_AMOUNT
	elif age >= RAIN_SEED_END_AGE and age < RAIN_SEED_END_AGE + STEP:
		surface_site_at(RAIN_SEED_SITE_ID).remaining = 0.0
		for agent in agents:
			if not agent.expedition and int(agent.forage_site) == RAIN_SEED_SITE_ID and agent.phase in ["outbound", "collect"]:
				agent.phase = "return"

func food_upkeep() -> float:
	var room_food := 0.0
	for room in rooms:
		if room.progress >= 1.0 and not is_removing(room):
			room_food += room_food_upkeep(room.kind)
	return 0.018 + mini(workers, 50) * 0.004 + maxi(0, workers - 50) * 0.001 + room_food / 60.0

func food_warning() -> bool:
	return food < maxf(3.0, food_upkeep() * 45.0) or (surface_food < 2 and food < 20)

func development_factor() -> float:
	# Poor food or humidity slows every brood stage before any lasting harm.
	var nourishment := lerpf(0.2, 1.0, clampf(food / 2.0, 0, 1))
	var climate := clampf(1.0 - absf(humidity - 0.55) * 1.6, 0.40, 1.0)
	var sanitation := clampf(1.0 - waste * 0.015, 0.55, 1.0)
	var nursery := 1.2 if completed("NURSERY_ROOM") > 0 else 1.0
	return clampf(nourishment * climate * nursery * sanitation * (1.0 + brood_care_bonus()), 0.15, 1.38)

func staffed_nurseries() -> int:
	var staffed: Dictionary = {}
	for agent in agents:
		if agent.phase == "nursing" and int(agent.slot) >= 0 and float(agent.get("task_delay", 0)) <= 0 and room_at(int(agent.slot)).get("kind", "") == "NURSERY_ROOM":
			staffed[int(agent.slot)] = true
	return staffed.size()

func laying_speed() -> float:
	# Carers who take eggs away free the queen to lay. Without any Nursery she
	# keeps her original rhythm, so no existing colony becomes slower.
	return 1.0 + NURSERY_LAY_BONUS * mini(MAX_LAYING_NURSERIES, staffed_nurseries())

func condition_speed() -> float:
	var weather := 0.72 if rain_active() else 1.0
	var nutrition := 0.65 if food <= 0.25 else 1.0
	return weather * nutrition * (1.08 if completed("VENTILATION_ROOM") > 0 else 1.0)

# left_at is the colony time when the absence began.
func finish_away_progress(left_at: float = -1.0) -> void:
	# Absence never accumulates a lethal deadline waiting for the next frame.
	away_mode = false
	hunger_time = 0.0
	starvation_clock = 0.0
	var cycle := danger_cycle()
	if (encounter_warning() or enemy_present()) and left_at < encounter_start(cycle):
		# The warning started while the player was away, so the whole visit stays
		# harmless. Leaving after it appeared must not disarm the visitor.
		harmless_cycle = cycle
		contact_time = 0.0

func _lose_worker(index: int) -> void:
	if away_mode or index < 0 or index >= agents.size():
		return
	var lost_id := int(agents[index].id)
	if agents[index].phase == "spoil":
		spoil_pending += float(agents[index].cargo)
	agents.remove_at(index)
	if not carcass_haul.is_empty():
		carcass_haul.ids.erase(lost_id)
		var ready := 0
		for helper in agents:
			if int(helper.id) in carcass_haul.ids and helper.phase == "haul_return":
				ready += 1
		if carcass_haul.phase == "moving" and ready < HAUL_MIN_ANTS:
			carcass_haul.phase = "gathering"
			carcass_haul.timer = 0.0
			for helper in agents:
				if int(helper.id) in carcass_haul.ids and helper.phase == "haul_return":
					helper.phase = "haul_wait"
	workers -= 1
	lost_workers += 1
	_update_expedition_size()

func tick_conditions() -> void:
	var target := 0.68 if rain_active() and completed("VENTILATION_ROOM") > 0 else (0.88 if rain_active() else 0.55)
	# A nursery insulates brood from sudden changes in the surrounding earth.
	var response := 0.008 if completed("NURSERY_ROOM") > 0 and rain_active() else 0.014
	humidity = move_toward(humidity, target, STEP * response * (1.6 if completed("VENTILATION_ROOM") > 0 else 1.0))
	if food <= 0.25:
		hunger_time += STEP
	else:
		hunger_time = maxf(0.0, hunger_time - STEP * 3)
	if away_mode:
		starvation_clock = 0.0
		return
	if hunger_time >= HUNGER_GRACE:
		starvation_clock += STEP
		if starvation_clock >= STARVATION_INTERVAL:
			starvation_clock = 0.0
			if workers > 0:
				_lose_worker(agents.size() - 1)
	else:
		starvation_clock = 0.0

func danger_cycle() -> int:
	return int(floor((elapsed - DANGER_START) / DANGER_INTERVAL)) if elapsed >= DANGER_START else -1

# Each set of four visits holds every kind in a shuffled order. The seed and the
# visit number decide everything, so loading a save can never change a visit.
func _visit(cycle: int) -> Dictionary:
	if cycle < encounter_from:
		return {"kind": "spider", "delay": 0, "reversed": false}
	var key := Vector3i(encounter_seed, encounter_from, cycle)
	if _visit_cache.get("key") == key:
		return _visit_cache
	var index := cycle - encounter_from
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(encounter_seed, index / 4))
	var kinds: Array = ENCOUNTERS.keys()
	for i in range(3, 0, -1):
		var other := rng.randi_range(0, i)
		var kind: String = kinds[i]
		kinds[i] = kinds[other]
		kinds[other] = kind
	var chosen: String = kinds[index % 4]
	if chosen == "hunter" and index < VISITS_BEFORE_HUNTER:
		chosen = "spider"
	rng.seed = hash(key)
	_visit_cache = {"key": key, "kind": chosen, "delay": rng.randi_range(0, MAX_VISIT_DELAY), "reversed": rng.randi_range(0, 1) == 1}
	return _visit_cache

func encounter_kind(cycle: int = danger_cycle()) -> String:
	return _visit(cycle).kind

func encounter_start(cycle: int) -> float:
	return DANGER_START + cycle * DANGER_INTERVAL + float(_visit(cycle).delay)

func _encounter_age() -> float:
	var cycle := danger_cycle()
	return elapsed - encounter_start(cycle) if cycle >= 0 else -1.0

func encounter_warning() -> bool:
	var age := _encounter_age()
	return age >= 0 and age < DANGER_WARNING

func encounter_present() -> bool:
	var age := _encounter_age() - DANGER_WARNING
	return age >= 0 and age < float(ENCOUNTERS[encounter_kind()].stay)

func enemy_max_health() -> float:
	return ENCOUNTERS[encounter_kind()].health

# A spider or beetle that is here and not yet beaten.
func enemy_present() -> bool:
	return encounter_present() and enemy_max_health() > 0 and (enemy_cycle != danger_cycle() or enemy_health > 0)

func danger_warning() -> bool:
	return encounter_warning() and encounter_kind() in PREDATORS

func danger_active() -> bool:
	return enemy_present() and encounter_kind() in PREDATORS

func enemy_moves_right() -> bool:
	return _visit(maxi(0, danger_cycle())).reversed

func enemy_position() -> Vector2:
	var visit := _visit(maxi(0, danger_cycle()))
	var progress := clampf((_encounter_age() - DANGER_WARNING) / float(ENCOUNTERS[visit.kind].stay), 0, 1)
	return Vector2(lerpf(300, 500, progress) if visit.reversed else lerpf(500, 300, progress), 249 + sin(progress * TAU) * 1.5)

func combat_position(agent: Dictionary) -> Vector2:
	var id := int(agent.id)
	return SURFACE_FOOD + Vector2((id % 3 - 1) * 6, (id / 3 % 2) * 4 - 2)

func _update_expedition_size() -> void:
	expedition_size = 0
	for agent in agents:
		if agent.get("expedition", false):
			expedition_size += 1

func _send_group(amount: int) -> bool:
	sync_agents()
	var available: Array = []
	var expedition_travel := {}
	for agent in agents:
		if agent.expedition or agent.cargo > 0 or agent.phase not in ["idle", "digging", "outbound", "collect", "nursing", "guarding", "tending_stock", "cleaning"]:
			continue
		if agent.phase in ["outbound", "collect"]:
			var position := worker_route_position(agent, agent.travel)
			var route := forage_route(int(agent.slot))
			var travel := _project_route(route, position)
			# Workers on a different surface branch must finish their own trip.
			if NestArt.point_along(route, travel).distance_to(position) > 1.0:
				continue
			expedition_travel[agent.id] = travel
		available.append(agent)
	if available.size() < amount:
		return false
	# Recruit free soldiers first; loaded carriers and reserved processing batches
	# are never interrupted by this explicit order.
	available.sort_custom(func(a: Dictionary, b: Dictionary):
		var soldier_a: bool = a.get("caste", "worker") == "soldier"
		var soldier_b: bool = b.get("caste", "worker") == "soldier"
		return soldier_a if soldier_a != soldier_b else int(a.id) < int(b.id))
	for i in amount:
		var agent: Dictionary = available[i]
		agent["expedition"] = true
		agent["cargo_kind"] = "plant"
		agent.forage_site = -1
		if not expedition_travel.has(agent.id):
			agent.slot = storage_slot()
		agent.travel = expedition_travel.get(agent.id, 0.0)
		agent.phase = "combat" if agent.travel >= 1.0 else "outbound"
	_update_expedition_size()
	return true

func dispatch_expedition() -> bool:
	_update_expedition_size()
	return expedition_size == 0 and workers >= 3 and _send_group(3)

func reinforce_expedition() -> bool:
	_update_expedition_size()
	return expedition_size > 0 and expedition_size < 6 and _send_group(mini(3, 6 - expedition_size))

func retreat_expedition() -> void:
	_update_expedition_size()
	for agent in agents:
		if not agent.get("expedition", false):
			continue
		agent["expedition"] = false
		agent.forage_site = -1
		if agent.phase in ["outbound", "collect", "combat"]:
			agent.phase = "return"
	# Leaving before the strike saves the team.
	if expedition_size > 0:
		contact_time = 0.0
	_update_expedition_size()

func expedition_status() -> String:
	_update_expedition_size()
	if expedition_size == 0:
		return "none"
	var at_surface := 0
	for agent in agents:
		if agent.get("expedition", false) and agent.phase == "combat":
			at_surface += 1
	if at_surface == 0:
		return "travelling"
	return "fighting" if agents.any(is_fighting) else "guarding"

# The whole team at the surface engages together.
func is_fighting(agent: Dictionary) -> bool:
	return agent.get("expedition", false) and agent.phase == "combat" and enemy_present() and harmless_cycle != danger_cycle() and SURFACE_FOOD.distance_to(enemy_position()) <= 52

# Once a fight runs, only the ants already there count.
func expedition_strength() -> float:
	var fighting := expedition_status() == "fighting"
	var total := 0.0
	for agent in agents:
		if agent.get("expedition", false) and (not fighting or agent.phase == "combat"):
			total += combat_strength(agent)
	return total

# The smallest team strength that wins before the predator's next strike. The
# team still deals damage in the step of the strike, before it lands.
func safe_strength() -> int:
	return ceili(enemy_health / (FIGHTER_DAMAGE * maxf(STEP, CONTACT_GRACE - contact_time) * guard_combat_bonus()))

func combat_progress() -> float:
	return clampf(1.0 - enemy_health / maxf(1.0, enemy_max_health()), 0, 1)

func tick_danger() -> void:
	var cycle := danger_cycle()
	if cycle != enemy_cycle:
		enemy_cycle = cycle
		enemy_health = enemy_max_health()
		contact_time = 0.0
	if encounter_kind() == "windfall":
		_tick_windfall()
	if away_mode and enemy_present():
		return # The strike clock waits for the player; absence cannot reset it.
	if cycle == harmless_cycle or not enemy_present():
		contact_time = 0.0
		return
	var kind := encounter_kind()
	var enemy := enemy_position()
	var fighters := 0.0
	var exposed := -1
	for i in agents.size():
		if is_fighting(agents[i]):
			fighters += combat_strength(agents[i])
			exposed = i
	if fighters > 0:
		enemy_health = maxf(0.0, enemy_health - STEP * fighters * FIGHTER_DAMAGE * guard_combat_bonus())
		if enemy_health <= 0:
			contact_time = 0.0
			if kind in PREDATORS:
				defeated_predators += 1
				_create_carcass(cycle, enemy)
			if kind == "hunter":
				fungus = mini(MAX_FUNGUS, fungus + HUNTER_FUNGUS)
			return
	if kind == "beetle":
		if fighters <= 0:
			_beetle_eats(enemy)
		return
	# Fighters hold the spider's attention; each strike takes one of them.
	if exposed < 0:
		for i in range(agents.size() - 1, -1, -1):
			var agent: Dictionary = agents[i]
			if agent.phase not in ["outbound", "collect", "return", "carcass_outbound", "carcass_collect"]:
				continue
			if cycle == attacked_cycle and not agent.get("expedition", false):
				continue
			var position := worker_route_position(agent, agent.travel)
			if position.y < 275 and position.distance_to(enemy) <= 24:
				exposed = i
				break
	if exposed >= 0:
		contact_time += STEP
		if contact_time >= CONTACT_GRACE:
			if not agents[exposed].get("expedition", false):
				attacked_cycle = cycle
			_lose_worker(exposed)
			contact_time = 0.0
	else:
		contact_time = maxf(0.0, contact_time - STEP)

func _tick_windfall() -> void:
	var age := _encounter_age() - DANGER_WARNING
	if age < 0 or age >= STEP:
		return
	var emptiest: Dictionary = surface_sites[0]
	for site in surface_sites:
		if int(site.id) != RAIN_SEED_SITE_ID and float(site.capacity) - float(site.remaining) > float(emptiest.capacity) - float(emptiest.remaining):
			emptiest = site
	emptiest.remaining = minf(float(emptiest.capacity), float(emptiest.remaining) + SITE_REGROW_AMOUNT)
	emptiest.regrow_clock = 0.0

func _beetle_eats(position: Vector2) -> void:
	var nearest: Dictionary = {}
	for site in surface_sites:
		if int(site.id) != RAIN_SEED_SITE_ID and float(site.remaining) > 0 and (nearest.is_empty() or absf(float(site.x) - position.x) < absf(float(nearest.x) - position.x)):
			nearest = site
	if nearest.is_empty():
		return
	nearest.remaining = maxf(0.0, float(nearest.remaining) - STEP * BEETLE_APPETITE)
	if nearest.remaining <= 0:
		nearest.regrow_clock = SITE_REGROW_DELAY

static func is_removing(room: Dictionary) -> bool:
	return room.get("removing", false)

static func room_volume(kind: String) -> float:
	if kind == ROOT_HOLLOW:
		return 0.25
	if kind == "PANTRY_ROOM":
		return 1.15
	if kind == "LIVING_ROOM":
		return 1.1
	return 1.0

func _create_carcass(cycle: int, position: Vector2) -> void:
	if away_mode or cycle <= carcass_cycle:
		return
	# Keep the current body's pickup site fixed while another defeated spider
	# waits its turn. Carriers retain their own endpoint while returning home.
	carcass_cycle = cycle
	pending_carcasses.append({"amount": 18.0, "x": position.x, "y": position.y, "cycle": cycle})
	_activate_carcass()

func _activate_carcass() -> void:
	if carcass_remaining > 0.000001 or pending_carcasses.is_empty():
		return
	var body: Dictionary = pending_carcasses.pop_front()
	carcass_remaining = float(body.amount)
	carcass_position = Vector2(float(body.x), float(body.y))

# A single finite body is carried by a team, never divided into invisible
# payloads. Progress follows the saved processor-to-surface floor backwards.
func haul_path() -> PackedVector2Array:
	return _pack_path(carcass_haul.get("path",[]))

func haul_position(progress: float = -1.0) -> Vector2:
	if carcass_haul.is_empty():
		return carcass_position
	return NestArt.point_along(haul_path(),float(carcass_haul.progress) if progress < 0 else progress)

func haul_angle(progress: float = -1.0) -> float:
	var path := haul_path()
	if path.size() < 2:
		return 0.0
	var value := float(carcass_haul.progress) if progress < 0 else progress
	var reach := 3.0/maxf(1.0,_path_length(path))
	return (NestArt.point_along(path,maxf(0,value-reach))-NestArt.point_along(path,minf(1,value+reach))).angle()

func haul_participant_progress(id: int, progress: float = -1.0) -> float:
	if carcass_haul.is_empty():
		return 0.0
	var value := float(carcass_haul.progress) if progress < 0 else progress
	var index: int = carcass_haul.ids.find(id)
	var offset := -18.0 if index == 0 else 18.0 if index == 1 else -7.0
	return clampf(value+offset/maxf(1.0,_path_length(haul_path())),0,1)

func haul_participant_position(id: int, progress: float = -1.0) -> Vector2:
	var value := haul_participant_progress(id,progress)
	return NestArt.point_along(haul_path(),value)

func haul_status() -> Dictionary:
	var ready := 0
	for agent in agents:
		if agent.phase in ["haul_wait","haul_return"]:
			ready += 1
	var reason := ""
	if carcass_remaining > 0:
		if processing_slot() < 0:
			reason = "processing_locked"
		elif work_priority("foraging") == 0 and (carcass_haul.is_empty() or carcass_haul.phase == "gathering"):
			reason = "foraging_off"
		elif sheltering() and haul_position().y < 280:
			reason = "sheltering"
		elif ready < HAUL_MIN_ANTS:
			reason = "waiting_team"
	return {"phase":str(carcass_haul.get("phase","waiting" if carcass_remaining>0 else "none")),"ready":ready,"required":HAUL_MIN_ANTS,
		"amount":carcass_remaining,"progress":float(carcass_haul.get("progress",1.0)),"slot":int(carcass_haul.get("slot",-1)),"wait_reason":reason}

func resting_slot(agent: Dictionary) -> int:
	var original := int(agent.slot)
	var choices: Array[int] = [original]
	for room in rooms:
		if room.kind == "LIVING_ROOM" and room.progress >= 1 and not is_removing(room) and int(room.slot) not in choices:
			choices.append(int(room.slot))
	if original >= 0 and -1 not in choices and choices.size() > 1:
		choices.append(-1)
	return choices[posmod(int(agent.id)-1,choices.size())]

func _release_haul_team() -> void:
	for agent in agents:
		if agent.phase in ["haul_outbound","haul_wait","haul_return"]:
			agent.phase = "return"
			agent.task_delay = 0.0
	if not carcass_haul.is_empty():
		carcass_haul.ids = []
		carcass_haul.phase = "gathering"
		carcass_haul.timer = 0.0

func _potential_haul_helpers() -> int:
	var count := 0
	for agent in agents:
		if agent.phase in ["haul_outbound", "haul_wait", "haul_return"] or (not agent.expedition and (not assignment_manual or int(agent.assigned_room) < 0)):
			count += 1
	return count

func _tick_carcass_haul() -> void:
	if carcass_remaining <= 0:
		return
	# A lone survivor must remain free to feed the colony and raise a helper.
	if _potential_haul_helpers() < HAUL_MIN_ANTS:
		_release_haul_team()
		return
	if carcass_haul.is_empty():
		if processing_slot() < 0 or work_priority("foraging") == 0 or sheltering():
			return
		# Existing saved solo pickups finish against their old source first.
		for agent in agents:
			if agent.phase in ["carcass_outbound","carcass_collect"]:
				return
		var slot := processing_slot()
		carcass_haul = {"serial":carcasses_delivered+1,"phase":"gathering","slot":slot,"progress":1.0,"timer":0.0,"amount":carcass_remaining,
			"path":_save_path(_route_to_surface(slot,carcass_position)),"ids":[]}
	var ids: Array = []
	var team: Array = []
	for agent in agents:
		if int(agent.id) in carcass_haul.ids and agent.phase in ["haul_outbound","haul_wait","haul_return"]:
			ids.append(int(agent.id))
			team.append(agent)
	carcass_haul.ids = ids
	if not room_is_open(int(carcass_haul.slot)) or room_at(int(carcass_haul.slot)).kind != "PROCESSING_ROOM":
		_release_haul_team()
		return
	if sheltering() and haul_position().y < 280:
		_release_haul_team()
		return
	var already_pulling := 0
	for agent in team:
		if agent.phase == "haul_return":
			already_pulling += 1
	if carcass_haul.phase == "moving" and already_pulling < HAUL_MIN_ANTS:
		carcass_haul.phase = "gathering"
		carcass_haul.timer = 0.0
		for agent in team:
			if agent.phase == "haul_return":
				agent.phase = "haul_wait"
	if carcass_haul.phase == "gathering":
		if work_priority("foraging") == 0:
			_release_haul_team()
			return
		var candidates: Array = []
		for agent in agents:
			if agent.phase == "idle" and not agent.expedition and agent.cargo <= 0 and (not assignment_manual or int(agent.assigned_room)<0):
				candidates.append(agent)
		candidates.sort_custom(func(a: Dictionary,b: Dictionary):
			var carrier_a: bool = a.get("caste","worker") == "carrier"
			var carrier_b: bool = b.get("caste","worker") == "carrier"
			return carrier_a if carrier_a != carrier_b else int(a.id)<int(b.id))
		for agent in candidates:
			if team.size() >= HAUL_TEAM_SIZE:
				break
			agent.task_delay = _station_delay(resting_slot(agent),int(carcass_haul.slot))
			agent.slot = int(carcass_haul.slot)
			agent.phase = "haul_outbound"
			agent.cargo_kind = "protein"
			agent.carcass_x = carcass_position.x
			agent.carcass_y = carcass_position.y
			agent.travel = 0.0
			agent.timer = 0.0
			carcass_haul.ids.append(int(agent.id))
			team.append(agent)
		var ready := 0
		for agent in team:
			if agent.phase == "haul_outbound":
				if float(agent.task_delay) > 0:
					agent.task_delay = roundf(maxf(0,float(agent.task_delay)-STEP*condition_speed())*1000000.0)/1000000.0
				else:
					agent.travel = roundf(minf(float(carcass_haul.progress),float(agent.travel)+STEP*WALK_SPEED*condition_speed()/maxf(1,_path_length(haul_path())))*1000000.0)/1000000.0
					if float(agent.travel) >= float(carcass_haul.progress):
						agent.phase = "haul_wait"
			if agent.phase == "haul_wait":
				ready += 1
		if ready >= HAUL_MIN_ANTS:
			carcass_haul.timer = roundf((float(carcass_haul.timer)+STEP*condition_speed())*1000000.0)/1000000.0
			if carcass_haul.timer >= 2.0:
				# Leave late helpers free to continue their existing approach; the
				# arrived pair alone can lift the body and the third joins en route.
				carcass_haul.phase = "moving"
				for agent in team:
					if agent.phase == "haul_wait":
						agent.phase = "haul_return"
		else:
			carcass_haul.timer = 0.0
	else:
		# A late third helper still walks to the body, then shares the pull.
		var pulling := 0
		for agent in team:
			if agent.phase == "haul_outbound":
				if float(agent.task_delay) > 0:
					agent.task_delay = roundf(maxf(0,float(agent.task_delay)-STEP*condition_speed())*1000000.0)/1000000.0
				else:
					agent.travel = roundf(minf(float(carcass_haul.progress),float(agent.travel)+STEP*WALK_SPEED*condition_speed()/maxf(1,_path_length(haul_path())))*1000000.0)/1000000.0
					if float(agent.travel) >= float(carcass_haul.progress):
						agent.phase = "haul_return"
			if agent.phase == "haul_return":
				pulling += 1
		if pulling < HAUL_MIN_ANTS:
			carcass_haul.phase = "gathering"
			carcass_haul.timer = 0.0
			return
		carcass_haul.progress = roundf(maxf(0,float(carcass_haul.progress)-STEP*HAUL_SPEED*condition_speed()/maxf(1,_path_length(haul_path())))*1000000.0)/1000000.0
		for agent in team:
			if agent.phase == "haul_return":
				agent.travel = float(carcass_haul.progress)
		if float(carcass_haul.progress) <= 0:
			raw_protein += carcass_remaining
			carcass_remaining = 0.0
			carcasses_delivered += 1
			for agent in team:
				agent.phase = "idle"
				agent.travel = 0.0
				agent.task_delay = 0.0
			carcass_haul.clear()

func first_room_slot(kind: String) -> int:
	for room in rooms:
		if room.kind == kind and room.progress >= 1.0 and not is_removing(room):
			return int(room.slot)
	return -1

func processing_slot() -> int:
	return first_room_slot("PROCESSING_ROOM")

func refuse_slot() -> int:
	return first_room_slot("REFUSE_ROOM")

func can_raise_caste(kind: String) -> bool:
	return kind in CASTES and (kind == "worker" or completed("REARING_ROOM") > 0)

func set_brood_caste(kind: String) -> bool:
	if not can_raise_caste(kind):
		return false
	selected_brood_caste = kind
	return true

func brood_caste_cost(kind: String) -> float:
	return float(CASTE_COSTS.get(kind, 0.0))

func caste_counts() -> Dictionary:
	var counts := {"worker": 0, "nurse": 0, "soldier": 0, "digger": 0, "carrier": 0, "miner": 0}
	for agent in agents:
		var kind: String = agent.get("caste", "worker")
		if kind in CASTES:
			counts[kind] += 1
	# Legacy fixtures and old saves may have adults awaiting their stable agent.
	counts.worker += maxi(0, workers - agents.size())
	return counts

func brood_stage_duration(item: Dictionary, stage: int = -1) -> float:
	var index := int(item.get("stage", 0)) if stage < 0 else stage
	if index < 0 or index >= STAGES.size():
		return 0.0
	var durations: Array = CASTE_DURATIONS.get(item.get("caste", "worker"), DURATIONS)
	return float(durations[index])

func brood_eta(item: Dictionary, to_adult: bool = false) -> float:
	var stage := int(item.get("stage", 0))
	if stage < 0 or stage >= STAGES.size():
		return 0.0
	var remaining := maxf(0.0, brood_stage_duration(item, stage) - float(item.get("age", 0)))
	if to_adult:
		for i in range(stage + 1, STAGES.size()):
			remaining += brood_stage_duration(item, i)
	return remaining / maxf(development_factor(), 0.001)

func combat_strength(agent: Dictionary) -> float:
	return 2.0 if agent.get("caste", "worker") == "soldier" else 1.0

func guard_combat_bonus() -> float:
	return 1.25 if completed("GUARD_ROOM") > 0 else 1.0

func room_at(slot: int) -> Dictionary:
	for room in rooms:
		if int(room.slot) == slot:
			return room
	return {}

func room_center(slot: int) -> Vector2:
	return MapLayout.HUB if slot < 0 else MapLayout.position_for(slot, rooms)

static func _pack_path(points: Array) -> PackedVector2Array:
	var path := PackedVector2Array()
	for point in points:
		path.append(Vector2(float(point[0]), float(point[1])))
	return path

static func _save_path(path: PackedVector2Array) -> Array:
	var points: Array = []
	for point in path:
		points.append([point.x, point.y])
	return points

func connection_path(a: int, b: int) -> PackedVector2Array:
	if a == b:
		return PackedVector2Array([room_center(a)])
	for room in rooms:
		if room.has("path") and ((int(room.slot) == b and room_parent(room) == a) or (int(room.slot) == a and room_parent(room) == b)):
			var path := _pack_path(room.path)
			if int(room.slot) == a:
				path.reverse()
			return path
	for connection in connections:
		if connection.has("path") and mini(a,b) == int(connection.a) and maxi(a,b) == int(connection.b):
			var path := _pack_path(connection.path)
			if a > b:
				path.reverse()
			return path
	if a < MapLayout.SLOT_COUNT and b < MapLayout.SLOT_COUNT:
		var legacy := MapLayout.connection_path(a, b)
		if not legacy.is_empty() or (a >= 0 and b >= 0):
			return legacy.duplicate()
	refresh_topology()
	var key := Vector2i(a,b)
	if not _segment_cache.has(key):
		_segment_cache[key] = MapLayout.route_between(room_center(a), room_center(b), rooms, [a,b],can_excavate_rock())
	return _segment_cache[key].duplicate()

func can_connect_rooms(a: int, b: int) -> bool:
	if a < -1 or b < -1 or a >= MAX_ROOM_ID or b >= MAX_ROOM_ID or a == b:
		return false
	if a >= 0 and b >= 0 and a < MapLayout.SLOT_COUNT and b < MapLayout.SLOT_COUNT:
		return MapLayout.can_connect(a,b)
	return not connection_path(a,b).is_empty()

func _path_meets_room(path: PackedVector2Array, point: Vector2) -> bool:
	for position in path:
		if ((position - point) / Vector2(96, 66)).length_squared() < 1.0:
			return true
	return false

func _free_parent(point: Vector2, requested: int) -> int:
	var candidates: Array[int] = []
	if requested == -2:
		candidates.append(-1)
		for room in rooms:
			if room_is_open(int(room.slot)):
				candidates.append(int(room.slot))
		candidates.sort_custom(func(a:int,b:int): return room_center(a).distance_squared_to(point) < room_center(b).distance_squared_to(point))
	elif room_is_open(requested):
		candidates.append(requested)
	for candidate in candidates:
		if not MapLayout.route_between(room_center(candidate), point, rooms, [candidate], can_excavate_rock()).is_empty():
			return candidate
	return -2

func can_excavate_rock() -> bool:
	for agent in agents:
		if agent.get("caste","worker") == "miner":
			return true
	return false

func room_fungus_cost(kind: String) -> int:
	return int(ROOM_FUNGUS_COSTS.get(kind,0))

static func room_food_cost(kind: String) -> float:
	return ROOM_FOOD_COSTS.get(kind, 0.0)

static func room_food_upkeep(kind: String) -> float:
	return ROOM_FOOD_PER_MINUTE.get(kind, 0.0)

func _reserve_room_food(room: Dictionary) -> void:
	var amount := room_food_cost(room.kind)
	if amount > 0.0:
		var reservation := {}
		_consume_food(amount, reservation)
		room["food_paid"] = reservation

func placement_error(kind: String, point: Vector2, parent: int = -2) -> String:
	if kind == ROOT_HOLLOW:
		if point != ROOT_HOLLOW_CENTER or not root_hollow_hint_visible():
			return "kind"
	elif kind not in ROOM_TYPES:
		return "kind"
	if fungus < room_fungus_cost(kind):
		return "fungus"
	if food < room_food_cost(kind):
		return "food"
	if rooms.size() >= MAX_ROOMS:
		return "limit"
	if not is_finite(point.x) or not is_finite(point.y):
		return "bounds"
	var error: String = MapLayout.placement_error(point, rooms, -2, can_excavate_rock())
	if error != "":
		return error
	for room in rooms:
		if _path_meets_room(room_segment(int(room.slot)), point):
			return "passage"
	for connection in connections:
		if _path_meets_room(connection_path(int(connection.a),int(connection.b)), point):
			return "passage"
	if _free_parent(point, parent) == -2:
		return "parent" if parent != -2 else "route"
	for slot in range(MapLayout.SLOT_COUNT, MAX_ROOM_ID):
		if room_at(slot).is_empty():
			return ""
	return "limit"

func placement_source(kind: String, point: Vector2, parent: int = -2) -> int:
	return _free_parent(point,parent) if placement_error(kind,point,parent) == "" else -2

func placement_path(kind: String, point: Vector2, parent: int = -2) -> PackedVector2Array:
	var source := placement_source(kind,point,parent)
	return MapLayout.route_between(room_center(source),point,rooms,[source],can_excavate_rock()) if source != -2 else PackedVector2Array()

func plan_room_at(kind: String, point: Vector2, parent: int = -2) -> int:
	if placement_error(kind, point, parent) != "":
		return -1
	parent = _free_parent(point, parent)
	var slot := MapLayout.SLOT_COUNT
	while slot < MAX_ROOM_ID and not room_at(slot).is_empty():
		slot += 1
	var path := MapLayout.route_between(room_center(parent), point, rooms, [parent], can_excavate_rock())
	var room := {"kind": kind, "slot": slot, "parent": parent, "x": point.x, "y": point.y, "path": _save_path(path), "progress": 0.0, "fungus_paid": room_fungus_cost(kind), "rock_cut": can_excavate_rock()}
	_reserve_room_food(room)
	rooms.append(room)
	fungus -= room_fungus_cost(kind)
	refresh_topology()
	return slot

func room_parent(room: Dictionary) -> int:
	return int(room.get("parent", MapLayout.branch_parent(int(room.slot))))

func room_is_open(slot: int) -> bool:
	if slot == -1:
		return true
	var room := room_at(slot)
	return not room.is_empty() and room.progress >= 1.0 and not is_removing(room)

func refresh_topology() -> void:
	if _topology_frozen:
		return
	# Nine rooms make a compact fingerprint cheap; this also covers editor/test
	# preview changes without retaining stale routes after a corridor opens.
	var signature := str(can_excavate_rock()) + ";"
	for room in rooms:
		signature += "%d:%d:%s:%s;" % [int(room.slot), room_parent(room), str(room.progress >= 1), str(is_removing(room)) + str(room.get("x", "")) + str(room.get("y", ""))]
	for connection in connections:
		signature += "%d-%d:%s;" % [int(connection.a), int(connection.b), str(connection.progress >= 1 and not is_removing(connection))]
	if signature != _topology_signature:
		_topology_signature = signature
		_topology_revision += 1
		_rock_face_job = -1
		_access_cache.clear()
		_segment_cache.clear()

func room_segment(slot: int) -> PackedVector2Array:
	var room := room_at(slot)
	if room.is_empty():
		return MapLayout.segment_to_slot(slot).duplicate()
	var parent := room_parent(room)
	if slot < MapLayout.SLOT_COUNT and parent == -1:
		return MapLayout.segment_to_slot(slot).duplicate()
	return connection_path(parent, slot)

func _append_path(target: PackedVector2Array, extension: PackedVector2Array) -> PackedVector2Array:
	for point in extension:
		if target.is_empty() or not target[-1].is_equal_approx(point):
			target.append(point)
	return target

func _graph_neighbors(slot: int) -> Array[int]:
	var result: Array[int] = []
	for room in rooms:
		var target := int(room.slot)
		var parent := room_parent(room)
		if not room_is_open(target) or not room_is_open(parent):
			continue
		if parent == slot and target not in result:
			result.append(target)
		elif target == slot and parent not in result:
			result.append(parent)
	for connection in connections:
		if connection.progress < 1 or is_removing(connection) or not room_is_open(int(connection.a)) or not room_is_open(int(connection.b)):
			continue
		var other := int(connection.b) if int(connection.a) == slot else int(connection.a) if int(connection.b) == slot else -2
		if other >= -1 and other not in result:
			result.append(other)
	return result

func _edge_path(source: int, target: int) -> PackedVector2Array:
	# Optional Queen links may take a different route than the original tree.
	for edge in connections:
		if mini(source,target) == int(edge.a) and maxi(source,target) == int(edge.b):
			return connection_path(source,target)
	if source == -1 and target < MapLayout.SLOT_COUNT:
		return _append_path(PackedVector2Array([MapLayout.HUB]), MapLayout.segment_to_slot(target))
	if target == -1:
		var path := _edge_path(-1, source)
		path.reverse()
		return path
	return connection_path(source, target)

func room_access_path(slot: int) -> PackedVector2Array:
	refresh_topology()
	if slot < 0:
		return PackedVector2Array([MapLayout.HUB])
	if _access_cache.has(slot):
		return _access_cache[slot].duplicate()
	var target_room := room_at(slot)
	if target_room.is_empty():
		return MapLayout.path_to_slot(slot).duplicate()
	# An unfinished room has one approach: its chosen completed parent.
	if not room_is_open(slot):
		var parent := room_parent(target_room)
		var path := room_access_path(parent)
		path = _append_path(path, room_segment(slot))
		_access_cache[slot] = path
		return path.duplicate()
	var costs: Dictionary = {-1: 0.0}
	var previous: Dictionary = {}
	var pending: Array[int] = [-1]
	var visited: Dictionary = {}
	while not pending.is_empty():
		var current := pending[0]
		for candidate in pending:
			if float(costs[candidate]) < float(costs[current]):
				current = candidate
		pending.erase(current)
		if visited.has(current):
			continue
		visited[current] = true
		if current == slot:
			break
		for neighbor in _graph_neighbors(current):
			var cost := float(costs[current]) + _path_length(_edge_path(current, neighbor))
			if cost < float(costs.get(neighbor, INF)):
				costs[neighbor] = cost
				previous[neighbor] = current
				pending.append(neighbor)
	if not costs.has(slot):
		return PackedVector2Array([MapLayout.HUB])
	var chain: Array[int] = [slot]
	var cursor := slot
	while cursor != -1:
		cursor = int(previous[cursor])
		chain.push_front(cursor)
	var result := PackedVector2Array([MapLayout.HUB])
	for index in range(1, chain.size()):
		result = _append_path(result, _edge_path(chain[index - 1], chain[index]))
	_access_cache[slot] = result
	return result.duplicate()

func _choose_parent(slot: int) -> int:
	var preferred := MapLayout.branch_parent(slot)
	if MapLayout.can_connect(preferred, slot) and room_is_open(preferred):
		return preferred
	var choice := -2
	var distance := INF
	for candidate in MapLayout.neighbors(slot):
		if not room_is_open(candidate):
			continue
		var length := _path_length(MapLayout.connection_path(candidate, slot))
		if length < distance:
			distance = length
			choice = candidate
	return choice

func can_access_slot(slot: int, source: int = -2) -> bool:
	if slot < 0 or slot >= MapLayout.SLOT_COUNT:
		return false
	return _choose_parent(slot) != -2 if source == -2 else room_is_open(source) and MapLayout.can_connect(source, slot)

func has_child_room(slot: int) -> bool:
	for room in rooms:
		if room_parent(room) == slot:
			return true
	return false

func has_connection(a: int, b: int) -> bool:
	for room in rooms:
		if (int(room.slot) == a and room_parent(room) == b) or (int(room.slot) == b and room_parent(room) == a):
			return true
	for connection in connections:
		if (int(connection.a) == a and int(connection.b) == b) or (int(connection.a) == b and int(connection.b) == a):
			return true
	return false

func plan_connection(a: int, b: int) -> bool:
	if a < -1 or b < -1 or not chamber_ready or not room_is_open(a) or not room_is_open(b) or not can_connect_rooms(a, b) or has_connection(a, b):
		return false
	var connection := {"a": mini(a, b), "b": maxi(a, b), "progress": 0.0, "rock_cut": can_excavate_rock()}
	if a == -1 or b == -1 or a >= MapLayout.SLOT_COUNT or b >= MapLayout.SLOT_COUNT:
		connection["path"] = _save_path(connection_path(mini(a,b),maxi(a,b)))
	connections.append(connection)
	refresh_topology()
	return true

func request_connection_removal(a: int, b: int) -> bool:
	# Optional links never provide a primary room's only route to the queen.
	for i in connections.size():
		var connection: Dictionary = connections[i]
		if (int(connection.a) == a and int(connection.b) == b) or (int(connection.a) == b and int(connection.b) == a):
			var closing_path := connection_path(a,b)
			if not carcass_haul.is_empty() and _route_uses_edge(haul_path(),closing_path):
				return false
			for agent in agents:
				if agent.phase in ["mining_outbound", "mining_collect", "mining_return"] and _route_uses_edge(mining_route(agent), closing_path):
					return false
			if connection.progress >= 1.0 and _surface_worker_uses_edge(closing_path):
				return false
			if is_removing(connection):
				return false
			if connection.progress < 1:
				retired_excavation += connection.progress * 0.25
				for agent in agents:
					if int(agent.get("work_job",-1)) == connection_work_key(int(connection.a),int(connection.b)):
						agent.phase = "idle"
						agent.slot = int(connection.a)
						agent.work_job = -1
						agent.work_delay = 0.0
				connections.remove_at(i)
			else:
				connection["removing"] = true
			refresh_topology()
			_invalidate_resource_access()
			return true
	return false

func _reroute_storage(slot: int) -> void:
	var destination := storage_slot()
	for agent in agents:
		if int(agent.slot) != slot:
			continue
		var position := worker_route_position(agent, agent.travel)
		agent.slot = processing_slot() if agent.get("cargo_kind", "plant") == "protein" else destination
		if agent.phase == "farming":
			_refund_farming_food(agent)
			agent.phase = "idle"
		if agent.phase == "processing":
			raw_protein += float(agent.get("processing_amount", 0.0))
			agent["processing_amount"] = 0.0
			agent.phase = "idle"
		if agent.phase in ["cleaning", "nursing", "tending_stock", "guarding", "room_service"]:
			agent.phase = "idle"
			agent["task_delay"] = 0.0
		agent.travel = _project_worker_route(agent, position)
		# A carrier must finish delivery even if the old store has been removed.
		# Outbound workers may continue from the common tunnel towards the seeds.
		if agent.phase == "deliver":
			agent.phase = "return"
			agent.timer = 0.0

func _release_cancelled_diggers(job: int) -> void:
	if spoil_pending > 0 and work_key() == job:
		_load_spoil(float(active_job().progress))
	for agent in agents:
		if int(agent.get("work_job", -1)) == job:
			agent.phase = "idle"
			agent.work_job = -1
			agent.work_delay = 0.0

func request_removal(slot: int) -> bool:
	if slot < 0 or slot >= MAX_ROOM_ID or has_child_room(slot):
		return false
	if not carcass_haul.is_empty() and (int(carcass_haul.slot) == slot or _path_meets_room(haul_path(),room_center(slot))):
		return false
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		if int(room.slot) != slot:
			continue
		if is_removing(room):
			return false
		for miner in agents:
			if miner.phase in ["mining_outbound", "mining_collect", "mining_return"] and (int(miner.slot) == slot or int(resource_at(int(miner.get("resource_id",-1))).get("access_slot",-2)) == slot or _path_meets_room(mining_route(miner),room_center(slot))):
				return false
		for connection in connections:
			if connection.progress >= 1.0 and not is_removing(connection) and slot in [int(connection.a), int(connection.b)]:
				if _surface_worker_uses_edge(connection_path(int(connection.a), int(connection.b))):
					return false
		for agent in agents:
			if int(agent.get("assigned_room", -1)) == slot:
				agent["assigned_room"] = -1
		if room.progress < 1.0:
			# Unfinished plans have no room benefits or active storage destination.
			retired_excavation += room.progress * room_volume(room.kind)
			var unfinished := 1.0 - float(room.progress)
			fungus = mini(MAX_FUNGUS, fungus + floori(float(room.get("fungus_paid", 0)) * unfinished))
			if room.has("food_paid"):
				var reservation: Dictionary = room.food_paid
				food += float(reservation.amount) * unfinished
				protein_food += float(reservation.protein) * unfinished
				_restore_plant_food(reservation.plants, unfinished)
			_release_cancelled_diggers(slot)
			rooms.remove_at(i)
		else:
			room["removing"] = true
		if not can_raise_caste(selected_brood_caste):
			selected_brood_caste = "worker"
		# Excluding the old room from storage selection must happen before rerouting.
		_reroute_storage(slot)
		for connection_index in range(connections.size() - 1, -1, -1):
			var connection: Dictionary = connections[connection_index]
			if int(connection.a) == slot or int(connection.b) == slot:
				retired_excavation += connection.progress * 0.25
				_release_cancelled_diggers(connection_work_key(int(connection.a), int(connection.b)))
				connections.remove_at(connection_index)
		refresh_topology()
		_invalidate_resource_access()
		return true
	return false

func storage_slot() -> int:
	for room in rooms:
		if room.kind == "PANTRY_ROOM" and room.progress >= 1.0 and not is_removing(room):
			return int(room.slot)
	return -1

func storage_position(slot: int) -> Vector2:
	return room_center(slot) if slot >= 0 else Vector2(152, 448)

func forage_route(slot: int) -> PackedVector2Array:
	return _route_to_surface(slot, SURFACE_FOOD)

func _route_to_surface(slot: int, endpoint: Vector2) -> PackedVector2Array:
	var route := PackedVector2Array([storage_position(slot), MapLayout.HUB])
	if slot >= 0:
		route = room_access_path(slot)
		route.reverse()
	route.append_array(NestArt.surface_tunnel())
	route.append(endpoint)
	return route

func surface_site_at(id: int) -> Dictionary:
	for site in surface_sites:
		if int(site.id) == id:
			return site
	return {}

func surface_site_visible(id: int) -> bool:
	return id != RAIN_SEED_SITE_ID or (rain_seed_time_remaining() > 0.0 and float(surface_site_at(id).remaining) > 0.0)

func carried_plant_kind(agent: Dictionary) -> String:
	return surface_site_at(int(agent.get("forage_site", -1))).get("kind", "seed")

func surface_site_position(id: int) -> Vector2:
	var site := surface_site_at(id)
	return SURFACE_FOOD if site.is_empty() else Vector2(float(site.x),float(site.y))

func surface_site_regrow_eta(id: int) -> float:
	return float(surface_site_at(id).get("regrow_clock",0))

func surface_priority(id: int) -> int:
	var site := surface_site_at(id)
	return -1 if site.is_empty() else int(site.get("priority",1))

func set_surface_priority(id: int, priority: int) -> bool:
	var site := surface_site_at(id)
	if site.is_empty() or not surface_site_visible(id) or priority < 0 or priority > 2:
		return false
	site.priority = priority
	# Priorities affect future departures only. Trips and their reserved cargo
	# remain intact, even when their source has just been set to Rest.
	_supply_cache.clear()
	return true

func _available_surface_food() -> float:
	var available := 0.0
	for site in surface_sites:
		if int(site.get("priority",1)) > 0:
			available += float(site.remaining)
	for agent in agents:
		if not agent.get("expedition",false) and agent.get("cargo_kind","plant") == "plant" and agent.phase in ["outbound","collect"] and surface_priority(maxi(0,int(agent.get("forage_site",-1)))) > 0:
			available -= cargo_capacity(agent)
	return maxf(0,available)

func _choose_surface_site(agent: Dictionary) -> int:
	var chosen := -1
	var best := INF
	var best_priority := -1
	for site in surface_sites:
		var priority := int(site.get("priority",1))
		if priority <= 0:
			continue
		var reserved := 0.0
		for other in agents:
			if other != agent and not other.get("expedition",false) and other.phase in ["outbound","collect"] and other.get("cargo_kind","plant") == "plant" and int(other.get("forage_site",-1)) == int(site.id):
				reserved += cargo_capacity(other)
		if float(site.remaining) - reserved <= 0.25:
			continue
		var distance := NestArt.surface_tunnel()[-1].distance_to(surface_site_position(int(site.id)))
		var score := distance + reserved * 90.0
		if priority > best_priority or (priority == best_priority and score < best):
			best = score
			best_priority = priority
			chosen = int(site.id)
	return chosen

func _choose_plant_care() -> int:
	# Resting ants can help a harvested plant recover. Every trip must arrive
	# while it still matters; Rest and Priority keep their usual meaning.
	var chosen := -1
	var best := INF
	for site in surface_sites:
		var priority := int(site.get("priority", 1))
		if int(site.id) == RAIN_SEED_SITE_ID or priority <= 0 or float(site.remaining) > 0:
			continue
		var carers := 0
		for other in agents:
			if other.get("cargo_kind", "plant") == "care" and other.phase in ["outbound", "collect"] and int(other.get("forage_site", -1)) == int(site.id):
				carers += 1
		if carers >= PLANT_CARERS_PER_SITE:
			continue
		var distance := _path_length(_route_to_surface(storage_slot(), surface_site_position(int(site.id))))
		if float(site.regrow_clock) - carers * PLANT_CARE_BONUS <= distance / (WALK_SPEED * condition_speed()) + PLANT_CARE_TIME:
			continue
		var score := distance - priority * 5000.0
		if score < best:
			best = score
			chosen = int(site.id)
	return chosen

func _start_plant_care(agent: Dictionary) -> void:
	if _no_plant_care or sheltering() or departure_clock > 0 or work_priority("foraging") <= 0:
		return
	# Keep a few ants home for digging, hauling and sudden work.
	if _task_count(["idle"]) <= PLANT_CARE_RESERVE:
		return
	var site := _choose_plant_care()
	if site < 0:
		# Later ants in this pass would only repeat the same empty search.
		_no_plant_care = _topology_frozen
		return
	agent.phase = "outbound"
	agent.cargo_kind = "care"
	agent.slot = _nearest_room_slot("PANTRY_ROOM", int(agent.slot))
	agent.forage_site = site
	agent.travel = 0.0
	departure_clock = DEPARTURE_INTERVAL

func _tick_surface_sites() -> void:
	for site in surface_sites:
		if int(site.id) == RAIN_SEED_SITE_ID or float(site.remaining) > 0:
			continue
		site.regrow_clock = maxf(0, float(site.regrow_clock) - STEP)
		if site.regrow_clock <= 0:
			site.remaining = minf(SITE_REGROW_AMOUNT,float(site.capacity))
			site.regrow_clock = 0.0

func worker_route(agent: Dictionary) -> PackedVector2Array:
	var endpoint := surface_site_position(int(agent.get("forage_site",-1))) if not agent.get("expedition",false) else SURFACE_FOOD
	if agent.get("cargo_kind", "plant") == "protein" or agent.phase in ["carcass_outbound", "carcass_collect"]:
		endpoint = Vector2(float(agent.get("carcass_x", carcass_position.x)), float(agent.get("carcass_y", carcass_position.y)))
	return _route_to_surface(int(agent.slot), endpoint)

func worker_route_length(agent: Dictionary) -> float:
	return _path_length(worker_route(agent))

func worker_route_position(agent: Dictionary, fraction: float) -> Vector2:
	return NestArt.point_along(worker_route(agent), fraction)

func _path_length(route: PackedVector2Array) -> float:
	var result := 0.0
	for i in range(1, route.size()):
		result += route[i - 1].distance_to(route[i])
	return result

func _project_worker_route(agent: Dictionary, position: Vector2) -> float:
	return _project_route(worker_route(agent), position)

func _project_route(route: PackedVector2Array, position: Vector2) -> float:
	var total := _path_length(route)
	var along := 0.0
	var best := INF
	var fraction := 0.0
	for i in range(1, route.size()):
		var segment := route[i] - route[i - 1]
		var length := segment.length()
		if length <= 0:
			continue
		var t := clampf((position - route[i - 1]).dot(segment) / segment.length_squared(), 0, 1)
		var distance := position.distance_squared_to(route[i - 1] + segment * t)
		if distance < best:
			best = distance
			fraction = (along + length * t) / maxf(total, 0.001)
		along += length
	return roundf(fraction * 1000000.0) / 1000000.0

func route_length(slot: int) -> float:
	var route := forage_route(slot)
	var length := 0.0
	for i in range(1, route.size()):
		length += route[i - 1].distance_to(route[i])
	return length

func route_position(slot: int, fraction: float) -> Vector2:
	var route := forage_route(slot)
	var remaining := route_length(slot) * clampf(fraction, 0, 1)
	for i in range(1, route.size()):
		var length := route[i - 1].distance_to(route[i])
		if remaining <= length:
			return route[i - 1].lerp(route[i], remaining / length)
		remaining -= length
	return route[-1]

func _append_agent(caste: String = "worker") -> void:
	agents.append({"id": next_agent_id, "caste": caste, "assigned_room": -1, "resource_id": -1, "forage_site": -1, "farming_input": 0.0, "phase": "idle", "travel": 0.0, "cargo": 0.0, "slot": -1, "timer": 0.0, "expedition": false, "cargo_kind": "plant", "carcass_x": SURFACE_FOOD.x, "carcass_y": SURFACE_FOOD.y, "processing_amount": 0.0, "work_job": -1, "work_delay": 0.0, "task_delay": 0.0})
	next_agent_id += 1

func sync_agents() -> void:
	while agents.size() < workers:
		_append_agent()

func cargo_capacity(agent: Dictionary) -> float:
	return 3.0 if agent.get("caste", "worker") == "carrier" else 2.0

func set_assignment_mode(manual: bool) -> void:
	assignment_manual = manual

func assignment_room_kind(agent: Dictionary) -> String:
	return str(room_at(int(agent.get("assigned_room", -1))).get("kind", ""))

func can_assign_agent_to_room(id: int, slot: int) -> bool:
	if slot < 0 or not room_is_open(slot):
		return false
	for agent in agents:
		if int(agent.id) == id:
			return true
	return false

func assign_agent_to_room(id: int, slot: int) -> bool:
	if not can_assign_agent_to_room(id,slot):
		return false
	for agent in agents:
		if int(agent.id) == id:
			agent["assigned_room"] = slot
			return true
	return false

func unassign_agent(id: int) -> bool:
	for agent in agents:
		if int(agent.id) == id:
			agent["assigned_room"] = -1
			return true
	return false

func _assign_manual(agent: Dictionary) -> bool:
	if not assignment_manual or int(agent.get("assigned_room", -1)) < 0 or agent.get("expedition", false):
		return false
	var slot := int(agent.assigned_room)
	if not room_is_open(slot):
		agent.assigned_room = -1
		return false
	var kind := assignment_room_kind(agent)
	if is_brood_room(kind) and _nursery_brood_count(slot) > 0:
		_start_station(agent, "nursing", slot, 6.0)
	elif kind == "GUARD_ROOM":
		_start_station(agent, "guarding", slot, 8.0)
	elif kind == "PROCESSING_ROOM" and raw_protein > 0.001 and food < food_capacity():
		_start_station(agent, "processing", slot, 6.0)
		agent.processing_amount = minf(2.0,raw_protein)
		raw_protein -= agent.processing_amount
	elif kind == "REFUSE_ROOM" and waste >= 1.0:
		_start_station(agent, "cleaning", slot, 4.0)
	elif kind == "FUNGUS_FARM" and _can_farm(slot):
		_start_station(agent,"farming",slot,8.0)
	elif kind == "MINE_ROOM" and _start_mining(agent,slot):
		pass
	elif kind == "PANTRY_ROOM" and _start_seed_trip(agent, slot):
		pass
	elif kind == "PANTRY_ROOM" and not sheltering() and departure_clock <= 0 and _plant_food_needed():
		agent.phase = "outbound"
		agent.slot = slot
		agent.cargo_kind = "plant"
		agent.forage_site = _choose_surface_site(agent)
		if agent.forage_site < 0:
			_start_station(agent,"room_service",slot,5.0)
			return true
		agent.travel = 0.0
		departure_clock = DEPARTURE_INTERVAL
		if not _supply_cache.is_empty():
			_supply_cache.surface -= cargo_capacity(agent)
			_supply_cache.space -= cargo_capacity(agent) * _stored_worth(agent)
	else:
		_start_station(agent,"room_service",slot,5.0)
	if not _assignment_counts.is_empty():
		_assignment_counts[work_role(agent)] += 1
		_assignment_counts.idle = maxi(0,int(_assignment_counts.idle)-1)
	return true

func _task_count(phases: Array) -> int:
	var result := 0
	# Protein carriers are the one case the phase name alone cannot identify.
	if not _phase_tally.is_empty() and "carcass_outbound" not in phases:
		for phase in phases:
			result += int(_phase_tally.get(phase, 0))
		return result
	for agent in agents:
		if agent.phase in phases or (agent.get("cargo_kind", "plant") == "protein" and agent.phase in ["return", "deliver"] and "carcass_outbound" in phases):
			result += 1
	return result

func _recount_phase(from: String, to: String) -> void:
	if from != to:
		_phase_tally[from] -= 1
		_phase_tally[to] = int(_phase_tally.get(to, 0)) + 1

func work_priority(role: String) -> int:
	if role == "foraging" and not gather_priority:
		return 0
	return int(work_priorities.get(role, 0))

func set_work_priority(role: String, level: int) -> bool:
	if role not in WORK_ROLES or level < 0 or level > 2:
		return false
	work_priorities[role] = level
	if role == "foraging":
		gather_priority = level > 0
	elif role == "digging" and level == 0 and spoil_pending > 0:
		_load_spoil(float(active_job().get("progress", 0.0)))
	return true

func work_role(agent: Dictionary) -> String:
	match str(agent.phase):
		"digging", "spoil": return "digging"
		"outbound", "collect", "return", "deliver", "carcass_outbound", "carcass_collect":
			return "guarding" if agent.get("expedition", false) else "foraging"
		"haul_outbound", "haul_wait", "haul_return": return "foraging"
		"mining_outbound", "mining_collect", "mining_return":
			return "foraging" if int(agent.get("resource_id", -1)) == ROOT_SEED_CACHE_ID else "processing"
		"processing", "cleaning", "tending_stock", "room_service", "farming": return "processing"
		"nursing": return "nursing"
		"guarding", "combat": return "guarding"
	return "idle"

func role_counts() -> Dictionary:
	var counts := {"digging": 0, "foraging": 0, "nursing": 0, "processing": 0, "guarding": 0, "idle": 0}
	for agent in agents:
		# Plant care is spare-time work; it must not fill real foraging places.
		counts["idle" if agent.get("cargo_kind", "plant") == "care" and agent.phase in ["outbound", "collect", "return", "deliver"] else work_role(agent)] += 1
	return counts

static func is_brood_room(kind: String) -> bool:
	return kind in ["NURSERY_ROOM", "REARING_ROOM"]

func nursery_slot() -> int:
	for room in rooms:
		if is_brood_room(room.kind) and room_is_open(int(room.slot)):
			return int(room.slot)
	return -1

func _nursery_brood_count(slot: int) -> int:
	var slots: Array[int] = []
	for room in rooms:
		if is_brood_room(room.kind) and room_is_open(int(room.slot)):
			slots.append(int(room.slot))
	if slots.is_empty():
		return brood.size() if slot == -1 else 0
	var index := slots.find(slot)
	if index < 0:
		return 0
	var count := 0
	for i in brood.size():
		if i % slots.size() == index:
			count += 1
	return count

func _room_travel_distance(origin: int, destination: int) -> float:
	var from_path := room_access_path(origin) if origin >= 0 else PackedVector2Array([MapLayout.HUB, storage_position(-1)])
	var to_path := room_access_path(destination) if destination >= 0 else PackedVector2Array([MapLayout.HUB, storage_position(-1)])
	var shared := 0.0
	for index in range(1, mini(from_path.size(), to_path.size())):
		if not from_path[index].is_equal_approx(to_path[index]):
			break
		shared += from_path[index - 1].distance_to(from_path[index])
	return maxf(0.0, _path_length(from_path) + _path_length(to_path) - shared * 2)

func _nearest_room_slot(kind: String, origin: int, phase: String = "", places: int = 0) -> int:
	var choice := -1
	var best := INF
	for room in rooms:
		var slot := int(room.slot)
		if room.kind != kind or not room_is_open(slot):
			continue
		var distance := _room_travel_distance(origin, slot)
		if places > 0:
			# Full chambers stay eligible as a last resort for saved older crews.
			var present := 0
			for other in agents:
				present += int(other.phase == phase and int(other.slot) == slot)
			distance += 100000.0 if present >= places else 0.0
		if distance < best:
			best = distance
			choice = slot
	return choice

func _nursing_slot(agent: Dictionary) -> int:
	var choice := -1
	var best := INF
	for room in rooms:
		var slot := int(room.slot)
		if not is_brood_room(room.kind) or not room_is_open(slot) or _nursery_brood_count(slot) == 0:
			continue
		var distance := _room_travel_distance(int(agent.slot), slot)
		for nurse in agents:
			if nurse.phase == "nursing" and int(nurse.slot) == slot:
				distance += 100000.0
		if distance < best:
			best = distance
			choice = slot
	return choice

func _nurses_at(slot: int) -> int:
	return agents.filter(func(ant: Dictionary): return ant.phase == "nursing" and int(ant.slot) == slot).size()

func _nursing_site_valid(agent: Dictionary) -> bool:
	if _nursery_brood_count(int(agent.slot)) == 0:
		return false
	if int(agent.slot) == -1:
		return nursery_slot() < 0
	var room := room_at(int(agent.slot))
	return not room.is_empty() and is_brood_room(room.kind) and room_is_open(int(agent.slot))

func nursing_position(agent: Dictionary) -> Vector2:
	var home := storage_position(int(agent.slot)) if int(agent.slot) >= 0 else Vector2(277, 434)
	var berth := int(agent.id) % 3
	return home + Vector2(-25 + berth * 25, 22 if berth == 1 else 8)

func guard_position(agent: Dictionary, time: float = -1.0) -> Vector2:
	var clock := elapsed if time < 0 else time
	if int(agent.slot) >= 0:
		return room_center(int(agent.slot)) + Vector2(sin(clock * 0.35 + int(agent.id)) * 28, 9)
	return NestArt.point_along(NestArt.surface_tunnel(), 0.06 + 0.04 * sin(clock * 0.35 + int(agent.id) * 0.7))

func active_nurses() -> int:
	var count := 0
	for agent in agents:
		if agent.phase == "nursing" and float(agent.get("task_delay", 0)) <= 0:
			count += 1
	return count

func brood_care_bonus() -> float:
	if brood.is_empty():
		return 0.0
	var care := 0.0
	for agent in agents:
		if agent.phase == "nursing" and float(agent.get("task_delay", 0)) <= 0:
			care += 0.075 if agent.get("caste", "worker") == "nurse" else 0.05
	return minf(0.15, care)

func _station_delay(origin: int, destination: int, guarding: bool = false) -> float:
	var from_path := room_access_path(origin) if origin >= 0 else PackedVector2Array([MapLayout.HUB, storage_position(-1)])
	var to_path := room_access_path(destination) if destination >= 0 else PackedVector2Array([MapLayout.HUB, storage_position(-1)])
	if guarding and destination < 0:
		to_path = PackedVector2Array([MapLayout.HUB, NestArt.surface_tunnel()[0]])
		to_path.append(NestArt.point_along(NestArt.surface_tunnel(), 0.10))
	var shared := 0.0
	for index in range(1, mini(from_path.size(), to_path.size())):
		if not from_path[index].is_equal_approx(to_path[index]):
			break
		shared += from_path[index - 1].distance_to(from_path[index])
	var travel := maxf(0.0, _path_length(from_path) + _path_length(to_path) - shared * 2)
	return roundf((travel / WALK_SPEED + 1.5) * 1000000.0) / 1000000.0

func _start_station(agent: Dictionary, phase: String, slot: int, duration: float) -> void:
	agent["task_delay"] = _station_delay(int(agent.slot), slot, phase == "guarding")
	agent.slot = slot
	if phase == "nursing":
		agent.task_delay = roundf((float(agent.task_delay) + storage_position(slot).distance_to(nursing_position(agent)) / WALK_SPEED) * 1000000.0) / 1000000.0
	agent.phase = phase
	agent.timer = duration

func _pass_limit(role: String) -> int:
	# Chambers, adults and priorities cannot change while the pass is running.
	if not _topology_frozen:
		return _role_limit(role)
	if not _limit_cache.has(role):
		_limit_cache[role] = _role_limit(role)
	return _limit_cache[role]

func _role_limit(role: String) -> int:
	match role:
		"digging": return 2
		"nursing":
			# Every brood room needs its own carer once enough adults are free.
			var brood_rooms := completed("NURSERY_ROOM") + completed("REARING_ROOM")
			var carers := maxi(1, mini(mini(brood_rooms, brood.size()), workers / 4))
			return carers + (1 if work_priority(role) == 2 and workers >= 6 else 0) if workers >= 4 else 0
		"processing":
			var extra := 0
			for kind in ["PROCESSING_ROOM", "REFUSE_ROOM", "FUNGUS_FARM", "MINE_ROOM"]:
				extra += maxi(0, completed(kind) - 1) * (PROCESSING_PLACES if kind == "PROCESSING_ROOM" else 1)
			return 4 + extra
		"guarding":
			var base := 2 if work_priority(role) == 2 and workers >= 6 else (1 if workers >= 3 else 0)
			return mini(3, base + (1 if base > 0 and completed("GUARD_ROOM") > 0 else 0))
		"foraging":
			var weight := 0
			for key in WORK_ROLES:
				weight += 3 if work_priority(key) == 2 else work_priority(key)
			return maxi(1, int(ceil(float(workers) * (3 if work_priority(role) == 2 else 1) / maxi(1, weight))))
	return 0

func visit_is_harmless() -> bool:
	return harmless_cycle >= 0 and harmless_cycle == danger_cycle() and (encounter_warning() or enemy_present())

func sheltering() -> bool:
	return not away_mode and not visit_is_harmless() and encounter_kind() in PREDATORS and (encounter_warning() or enemy_present())

func _stored_worth(agent: Dictionary) -> float:
	# The finite underground cache is delivered in exact seed units.
	if int(agent.get("resource_id", -1)) == ROOT_SEED_CACHE_ID:
		return 1.0
	return FOOD_STORE_KEEP if room_at(int(agent.slot)).get("kind", "") == "PANTRY_ROOM" else 1.0

func _incoming_plant_food() -> float:
	var amount := 0.0
	for agent in agents:
		if agent.get("expedition", false) or agent.get("cargo_kind", "plant") != "plant":
			continue
		if agent.phase in ["return", "deliver", "mining_return"]:
			amount += float(agent.cargo) * _stored_worth(agent)
		elif agent.phase in ["outbound", "collect", "mining_outbound", "mining_collect"]:
			amount += cargo_capacity(agent) * _stored_worth(agent)
	return amount

func _plant_food_needed() -> bool:
	if not _supply_cache.is_empty():
		return float(_supply_cache.surface) > 0.25 and float(_supply_cache.space) > 0.25
	return _available_surface_food() > 0.25 and food_capacity() - food - _incoming_plant_food() > 0.25

func _protein_needed() -> bool:
	# Legacy solo trips remain loadable, but new bodies use the shared team.
	return false

func _urgent_foragers() -> int:
	return mini(workers, maxi(1, mini(6, int(ceil(workers * 0.25)))))

func behavior_status() -> String:
	if sheltering():
		return "sheltering"
	if food_warning() and work_priority("foraging") > 0:
		return "food_urgent"
	if not brood.is_empty() and work_priority("nursing") > 0 and active_nurses() == 0 and workers >= 4:
		return "brood_care"
	for agent in agents:
		if agent.phase != "idle":
			return "balanced"
	for role in WORK_ROLES:
		if work_priority(role) > 0 and _role_available(role):
			return "balanced"
	return "resting"

func assignment_reason(agent: Dictionary) -> String:
	if agent.get("expedition", false):
		return "ordered_expedition"
	if sheltering() and (work_role(agent) == "foraging" or agent.phase == "idle"):
		return "sheltering"
	if assignment_manual and int(agent.get("assigned_room",-1)) >= 0 and int(agent.slot) == int(agent.assigned_room) and agent.phase in ["nursing","guarding","processing","cleaning","farming","room_service","mining_outbound","mining_collect","mining_return"]:
		return "manual_room"
	if work_role(agent) == "foraging" and food_warning():
		return "food_urgent"
	if agent.phase == "nursing" and float(agent.get("task_delay", 0)) <= 0:
		return "continuing_care"
	if agent.phase in ["nursing", "processing", "cleaning", "farming", "tending_stock"]:
		return "nearby_work"
	return "resting" if agent.phase == "idle" else "priority"

func _can_farm(slot: int) -> bool:
	if fungus >= MAX_FUNGUS or food_warning() or food - protein_food < 2.0 or food < 6.0 or not room_is_open(slot):
		return false
	for other in agents:
		if other.phase == "farming" and int(other.slot) == slot:
			return false
	return true

func farming_slot() -> int:
	if fungus >= 24:
		return -1
	for room in rooms:
		if room.kind == "FUNGUS_FARM" and _can_farm(int(room.slot)):
			return int(room.slot)
	return -1

func _tick_farming(agent: Dictionary) -> void:
	if float(agent.get("farming_input",0)) <= 0:
		if food_warning() or food - protein_food < 2 or food < 6 or fungus >= MAX_FUNGUS:
			agent.phase = "idle"
			return
		agent["farming_food"] = _take_plant_food(2.0)
		food -= 2.0
		agent.farming_input = 2.0
	var soil_speed := DAMP_FARM_SPEED if MapLayout.is_damp_soil(room_center(int(agent.slot))) else 1.0
	agent.timer = maxf(0, float(agent.timer) - STEP * condition_speed() * soil_speed)
	if agent.timer <= 0:
		if fungus < MAX_FUNGUS:
			fungus += 1
			fungus_harvested = mini(1000000000,fungus_harvested+1)
			agent.farming_input = 0.0
			agent.erase("farming_food")
		else:
			_refund_farming_food(agent)
		agent.phase = "idle"

func _cleaning_open() -> bool:
	# Each cleaner removes one unit, and each Refuse chamber seats one cleaner.
	return waste >= 1 and refuse_slot() >= 0 and _task_count(["cleaning"]) < mini(int(waste), completed("REFUSE_ROOM"))

func _processing_open() -> bool:
	return raw_protein > 0.001 and processing_slot() >= 0 and food < food_capacity() and _task_count(["processing"]) < PROCESSING_PLACES * completed("PROCESSING_ROOM")

func _role_available(role: String) -> bool:
	match role:
		"digging": return not active_job().is_empty() and diggers() < 2
		"nursing": return not brood.is_empty()
		"guarding": return chamber_ready
		"foraging": return _seed_cache_available() or (not sheltering() and departure_clock <= 0 and (_plant_food_needed() or _protein_needed()))
		"processing":
			return farming_slot() >= 0 or _cleaning_open() or _processing_open() or (storage_slot() >= 0 and food > 5 and elapsed - stock_tended_at >= 20 and _task_count(["tending_stock"]) == 0) or _mine_available()
	return false

func _assign_role(agent: Dictionary, role: String) -> void:
	match role:
		"digging": agent.phase = "digging"
		"nursing": _start_station(agent, "nursing", _nursing_slot(agent), 6.0)
		"guarding": _start_station(agent, "guarding", -1, 8.0)
		"processing":
			if _cleaning_open() and not (food_warning() and _processing_open()):
				_start_station(agent, "cleaning", _nearest_room_slot("REFUSE_ROOM", int(agent.slot), "cleaning", 1), 4.0)
			elif _processing_open():
				_start_station(agent, "processing", _nearest_room_slot("PROCESSING_ROOM", int(agent.slot), "processing", PROCESSING_PLACES), 6.0)
				agent.processing_amount = minf(2.0, raw_protein)
				raw_protein -= agent.processing_amount
			elif farming_slot() >= 0:
				_start_station(agent,"farming",farming_slot(),8.0)
			elif _start_mining(agent, first_room_slot("MINE_ROOM")):
				pass
			else:
				_start_station(agent, "tending_stock", _nearest_room_slot("PANTRY_ROOM", int(agent.slot)), 5.0)
		"foraging":
			if not _start_seed_trip(agent, storage_slot()):
				if _protein_needed() and not (food_warning() and _plant_food_needed()) and _task_count(["carcass_outbound", "carcass_collect"]) < 2:
					agent.phase = "carcass_outbound"
					agent.slot = _nearest_room_slot("PROCESSING_ROOM", int(agent.slot))
					agent.cargo_kind = "protein"
					agent.carcass_x = carcass_position.x
					agent.carcass_y = carcass_position.y
				else:
					agent.phase = "outbound"
					agent.slot = _nearest_room_slot("PANTRY_ROOM", int(agent.slot))
					agent.cargo_kind = "plant"
				if agent.cargo_kind == "plant":
					agent.forage_site = _choose_surface_site(agent)
					if agent.forage_site < 0:
						agent.phase = "idle"
						return
				agent.travel = 0.0
				departure_clock = DEPARTURE_INTERVAL
				if agent.cargo_kind == "plant" and not _supply_cache.is_empty():
					_supply_cache.surface -= cargo_capacity(agent)
					_supply_cache.space -= cargo_capacity(agent) * _stored_worth(agent)
	if not _assignment_counts.is_empty():
		_assignment_counts[role] += 1
		_assignment_counts.idle = maxi(0, int(_assignment_counts.idle) - 1)

func _assign_idle(agent: Dictionary) -> void:
	if agent.get("expedition", false):
		agent.phase = "outbound"
		agent.slot = storage_slot()
		agent.travel = 0.0
		agent.cargo_kind = "plant"
		return
	if _assign_manual(agent):
		return
	var counts := role_counts() if _assignment_counts.is_empty() else _assignment_counts
	# Use actual stored protein before sending the only free adult on a long
	# round trip. Other free adults can still open a surface supply route.
	if food_warning() and work_priority("processing") > 0 and raw_protein > 0.001 and processing_slot() >= 0 and _task_count(["processing"]) == 0:
		_assign_role(agent, "processing")
		return
	# Keep a supply route open before hunger becomes lethal. An explicit Off
	# remains authoritative; priority never creates food or cancels loaded cargo.
	if work_priority("foraging") > 0 and food_warning() and int(counts.foraging) < _urgent_foragers() and _role_available("foraging"):
		_assign_role(agent, "foraging")
		return
	# A specialist arriving between service boundaries may wait briefly for a
	# generalist to finish. Urgent food above and higher priorities below still
	# win, while a loaded delivery is never eligible for this handoff.
	if _specialist_handoff_pending(agent, counts):
		return
	var best := ""
	var score := -1
	for role in ["digging", "processing", "nursing", "guarding", "foraging"]:
		var priority := work_priority(role)
		if priority <= 0 or int(counts[role]) >= _pass_limit(role) or not _role_available(role) or (role == "digging" and work_hits_rock() and agent.get("caste","worker") != "miner"):
			continue
		var candidate := priority * 100
		if (role == "nursing" and agent.get("caste", "worker") == "nurse") or (role == "guarding" and agent.get("caste", "worker") == "soldier") or (role == "digging" and agent.get("caste", "worker") in ["digger","miner"]) or (role == "foraging" and agent.get("caste", "worker") == "carrier"):
			candidate += 45
		if role == "nursing" and int(counts.nursing) == 0:
			candidate += 35
		elif role == "processing":
			candidate += 25 if raw_protein > 0 or waste >= 1 else -45
		elif role == "foraging":
			candidate += 40 if food_warning() else 0
		if candidate > score:
			score = candidate
			best = role
	# Extra available workers can forage once the specialist shares are filled.
	if best == "" and work_priority("foraging") > 0 and _role_available("foraging"):
		best = "foraging"
	if best != "":
		_assign_role(agent, best)
	else:
		_start_plant_care(agent)

func _specialist_handoff_pending(agent: Dictionary, counts: Dictionary) -> bool:
	var role := "nursing" if agent.get("caste", "worker") == "nurse" else ("guarding" if agent.get("caste", "worker") == "soldier" else "")
	if role == "" or work_priority(role) <= 0 or not _role_available(role) or _role_limit(role) <= 0 or int(counts[role]) != _role_limit(role):
		return false
	for other in WORK_ROLES:
		if work_priority(other) > work_priority(role) and _role_available(other) and int(counts[other]) < _role_limit(other):
			return false
	for current in agents:
		if current.phase == role and not current.get("expedition", false) and current.get("caste", "worker") != agent.get("caste", "worker"):
			return true
	return false

func _continue_station(agent: Dictionary) -> bool:
	var role := work_role(agent)
	if assignment_manual and int(agent.get("assigned_room", -1)) >= 0:
		if int(agent.assigned_room) != int(agent.slot):
			return false
		if role == "nursing" and not _nursing_site_valid(agent):
			return false
		agent.timer = 6.0 if role == "nursing" else 8.0
		agent.task_delay = 0.0
		return true
	if work_priority(role) <= 0 or int(role_counts()[role]) > _role_limit(role):
		return false
	if food_warning() and work_priority("foraging") > 0 and not sheltering() and int(role_counts().foraging) < _urgent_foragers():
		return false
	if role == "nursing" and not _nursing_site_valid(agent):
		return false
	if role == "nursing" and _nurses_at(int(agent.slot)) > 1 and _nurses_at(_nursing_slot(agent)) == 0:
		return false
	var preferred := "nurse" if role == "nursing" else "soldier"
	if agent.get("caste", "worker") != preferred:
		for replacement in agents:
			if replacement.phase == "idle" and replacement.get("caste", "worker") == preferred and not replacement.get("expedition", false) and float(replacement.cargo) <= 0:
				return false
	for other in WORK_ROLES:
		if work_priority(other) > work_priority(role) and _role_available(other) and int(role_counts()[other]) < _role_limit(other):
			return false
	agent.timer = 6.0 if role == "nursing" else 8.0
	agent.task_delay = 0.0
	return true

func _assignment_rank(agent: Dictionary) -> int:
	if agent.get("caste","worker") == "miner" and work_priority("digging") > 0 and work_hits_rock():
		return -1
	if agent.get("caste", "worker") == "nurse" and not brood.is_empty() and work_priority("nursing") > 0:
		return 0
	if agent.get("caste", "worker") == "soldier" and work_priority("guarding") > 0:
		return 1
	if agent.get("caste", "worker") == "digger" and work_priority("digging") > 0:
		return 2
	if agent.get("caste", "worker") == "carrier" and work_priority("foraging") > 0:
		return 3
	return 4

func resource_at(id: int) -> Dictionary:
	for patch in resource_patches:
		if int(patch.id) == id:
			return patch
	return {}

func root_hollow_hint_visible() -> bool:
	var patch := resource_at(ROOT_SEED_CACHE_ID)
	if not chamber_ready or patch.is_empty() or patch.discovered or float(patch.remaining) <= 0.0:
		return false
	return not rooms.any(func(room): return room.kind == ROOT_HOLLOW)

func resource_position(id: int) -> Vector2:
	var patch := resource_at(id)
	return Vector2(float(patch.get("x",0)),float(patch.get("y",0)))

func resource_access_path(id: int) -> PackedVector2Array:
	return _pack_path(resource_at(id).get("access_path",[]))

func _discover_resources() -> void:
	var signature := ""
	for patch in resource_patches:
		signature += str(patch.id) + ":" + str(patch.x) + ":" + str(patch.y) + ";"
	var revision := topology_revision
	if revision == _resource_scan_revision and signature == _resource_scan_signature:
		return
	_resource_scan_revision = revision
	_resource_scan_signature = signature
	for patch in resource_patches:
		if patch.discovered and not patch.get("access_path",[]).is_empty():
			continue
		var point := resource_position(int(patch.id))
		for room in rooms:
			var slot := int(room.slot)
			if not room_is_open(slot):
				continue
			if Geometry2D.is_point_in_polygon(point,NestArt.outline(room.kind,room_center(slot),0.92)):
				var path := room_access_path(slot)
				path.append(point)
				patch.discovered = true
				patch.access_slot = slot
				patch.access_path = _save_path(path)
				break
			# A patch touched by the already opened branch can also be reached
			# along that floor; its endpoint stays inside the 12px passage.
			if patch.kind != "seed" and _discover_on_path(patch,room_access_path(slot),slot):
				break
		if patch.kind == "seed" or (patch.discovered and not patch.access_path.is_empty()):
			continue
		# A completed optional loop may expose a resource even when it is not
		# part of any room's shortest access route.
		for connection in connections:
			if connection.progress < 1 or is_removing(connection):
				continue
			var path := room_access_path(int(connection.a))
			path = _append_path(path,connection_path(int(connection.a),int(connection.b)))
			if _discover_on_path(patch,path,int(connection.b)):
				break

func _discover_on_path(patch: Dictionary, path: PackedVector2Array, slot: int) -> bool:
	var point := Vector2(float(patch.x),float(patch.y))
	for i in range(1,path.size()):
		var closest := Geometry2D.get_closest_point_to_segment(point,path[i-1],path[i])
		if closest.distance_to(point) <= 4.0:
			var prefix := PackedVector2Array()
			for j in i:
				prefix.append(path[j])
			prefix.append(closest)
			prefix.append(point)
			patch.discovered = true
			patch.access_slot = slot
			patch.access_path = _save_path(prefix)
			return true
	return false

static func _route_uses_edge(route: PackedVector2Array, edge: PackedVector2Array) -> bool:
	for fraction in [0.1,0.3,0.5,0.7,0.9]:
		var point := NestArt.point_along(edge,fraction)
		for i in range(1,route.size()):
			if Geometry2D.get_closest_point_to_segment(point,route[i-1],route[i]).distance_to(point) < 5.0:
				return true
	return false

func _surface_worker_uses_edge(edge: PackedVector2Array) -> bool:
	for agent in agents:
		if agent.phase in ["outbound", "collect", "return", "carcass_outbound", "carcass_collect"] and _route_uses_edge(worker_route(agent), edge):
			return true
	return false

func _open_connection(connection: Dictionary) -> void:
	# Preserve each travelling forager's position on shared stretches such as
	# the surface, even when the new shortcut changes the total trip length.
	var old_routes := {}
	for agent in agents:
		if int(agent.slot) >= 0 and agent.phase in ["outbound", "return", "carcass_outbound"] and agent.travel > 0.0 and agent.travel < 1.0:
			old_routes[agent.id] = worker_route(agent)
	connection.progress = 1.0
	for agent in agents:
		if not old_routes.has(agent.id):
			continue
		var route := worker_route(agent)
		var old_route: PackedVector2Array = old_routes[agent.id]
		if route != old_route:
			agent.travel = _project_route(route, NestArt.point_along(old_route, agent.travel))

func _invalidate_resource_access() -> void:
	var floors := _saved_floor_geometry(rooms,connections)
	for patch in resource_patches:
		if patch.discovered and not _resource_access_valid(patch,rooms,floors):
			patch.discovered = false
			patch.access_slot = -1
			patch.access_path = []
	_resource_scan_revision = -1
	_discover_resources()

func _between_access_paths(origin: PackedVector2Array, destination: PackedVector2Array) -> PackedVector2Array:
	var shared := 0
	while shared < mini(origin.size(),destination.size()) and origin[shared].is_equal_approx(destination[shared]):
		shared += 1
	var path := PackedVector2Array()
	for i in range(origin.size()-1,maxi(0,shared)-1,-1):
		path.append(origin[i])
	if shared > 0:
		path.append(origin[shared-1])
	for i in range(shared,destination.size()):
		path.append(destination[i])
	return path

func mining_origin_path(agent: Dictionary) -> PackedVector2Array:
	var origin := room_access_path(int(agent.slot))
	if int(agent.slot) == -1 and int(agent.get("resource_id", -1)) == ROOT_SEED_CACHE_ID:
		origin.append(storage_position(-1))
	return origin

func mining_route(agent: Dictionary) -> PackedVector2Array:
	var origin := mining_origin_path(agent)
	var destination := resource_access_path(int(agent.get("resource_id",-1)))
	return _between_access_paths(origin,destination) if not destination.is_empty() else PackedVector2Array([room_center(int(agent.slot))])

func mining_position(agent: Dictionary, fraction: float = -1.0) -> Vector2:
	return NestArt.point_along(mining_route(agent),float(agent.travel) if fraction < 0 else fraction)

func _mine_resource(slot: int) -> int:
	if slot < 0 or not room_is_open(slot) or room_at(slot).kind != "MINE_ROOM":
		return -1
	var chosen := -1
	var best := INF
	for patch in resource_patches:
		if patch.kind == "seed" or not patch.discovered or patch.get("access_path",[]).is_empty() or not room_is_open(int(patch.get("access_slot",-2))) or float(patch.remaining) <= 0:
			continue
		var reserved := 0.0
		for other in agents:
			if int(other.get("resource_id",-1)) == int(patch.id) and other.phase in ["mining_outbound","mining_collect"]:
				reserved += cargo_capacity(other)
		if float(patch.remaining) <= reserved:
			continue
		var route := _between_access_paths(room_access_path(slot),resource_access_path(int(patch.id)))
		var distance := _path_length(route)
		if distance < best:
			chosen = int(patch.id)
			best = distance
	return chosen

func _mine_available() -> bool:
	return _mine_resource(first_room_slot("MINE_ROOM")) >= 0

func _start_mining(agent: Dictionary, slot: int) -> bool:
	var resource := _mine_resource(slot)
	if resource < 0:
		return false
	_start_resource_trip(agent, slot, resource, str(resource_at(resource).kind))
	return true

func _seed_cache_available() -> bool:
	var patch := resource_at(ROOT_SEED_CACHE_ID)
	if not patch.get("discovered", false) or float(patch.remaining) <= 0.000001:
		return false
	var space := float(_supply_cache.space) if not _supply_cache.is_empty() else food_capacity() - food - _incoming_plant_food()
	if space <= 0.25:
		return false
	var reserved := 0.0
	for agent in agents:
		if int(agent.get("resource_id", -1)) == ROOT_SEED_CACHE_ID and agent.phase in ["mining_outbound", "mining_collect"]:
			reserved += cargo_capacity(agent)
	return float(patch.remaining) > reserved + 0.000001

func _start_seed_trip(agent: Dictionary, slot: int) -> bool:
	if not _seed_cache_available():
		return false
	_start_resource_trip(agent, slot, ROOT_SEED_CACHE_ID, "plant")
	agent.forage_site = -1
	if not _supply_cache.is_empty():
		_supply_cache.space -= cargo_capacity(agent)
	return true

func _start_resource_trip(agent: Dictionary, slot: int, resource: int, cargo_kind: String) -> void:
	agent.task_delay = _station_delay(int(agent.slot),slot)
	agent.slot = slot
	agent.resource_id = resource
	agent.phase = "mining_outbound"
	agent.cargo_kind = cargo_kind
	agent.travel = 0.0
	agent.timer = 0.0

func _tick_mining(agent: Dictionary) -> void:
	var patch := resource_at(int(agent.resource_id))
	var distance := maxf(1.0,_path_length(mining_route(agent)))
	if agent.phase == "mining_outbound":
		agent.travel = minf(1.0,float(agent.travel)+STEP*WALK_SPEED*condition_speed()/distance)
		if agent.travel >= 1.0:
			agent.phase = "mining_collect"
			agent.timer = 3.0
	elif agent.phase == "mining_collect":
		agent.timer = maxf(0.0,float(agent.timer)-STEP*condition_speed())
		if agent.timer <= 0:
			agent.cargo = minf(cargo_capacity(agent),float(patch.get("remaining",0)))
			if not patch.is_empty():
				patch.remaining -= agent.cargo
			agent.phase = "mining_return"
	else:
		agent.travel = maxf(0.0,float(agent.travel)-STEP*WALK_SPEED*condition_speed()/distance)
		if agent.travel <= 0:
			if agent.cargo_kind == "clay":
				clay_stock += float(agent.cargo)
			elif agent.cargo_kind == "plant":
				_deposit_plant_food(agent)
				if float(agent.cargo) > 0.0:
					return
			else:
				raw_protein += float(agent.cargo)
			agent.cargo = 0.0
			agent.phase = "idle"
			agent.resource_id = -1

func tick_workers() -> void:
	sync_agents()
	_activate_carcass()
	_tick_carcass_haul()
	_discover_resources()
	_tick_surface_sites()
	departure_clock = roundf(maxf(0.0, departure_clock - STEP) * 1000000.0) / 1000000.0
	# A planning pass reuses conservative counts and pickup reservations. This
	# avoids scanning every ant again for every resting ant in a large colony.
	# General diggers yield when the working face reaches stone. This opens a
	# physical work slot for a Miner instead of deadlocking behind two helpers.
	if work_hits_rock():
		for helper in agents:
			if helper.phase == "digging" and helper.get("caste","worker") != "miner":
				helper.phase = "idle"
	_assignment_counts = role_counts()
	_supply_cache = {"surface": _available_surface_food(), "space": food_capacity() - food - _incoming_plant_food()}
	# Give specialists first choice of an open matching job. Existing assignments
	# keep their physical trip, cargo and reservations until their normal boundary.
	# Rank each ant once; native [rank, id, index] sorting then needs no callbacks.
	var order: Array = []
	for index in agents.size():
		order.append([_assignment_rank(agents[index]), int(agents[index].id), index])
	order.sort()
	var ordered_agents: Array = order.map(func(entry: Array): return agents[entry[2]])
	# Agents cannot open or close passages in this pass; the excavation that can
	# runs later in tick(). Fingerprint the nest once, not for every route lookup.
	refresh_topology()
	_topology_frozen = true
	var hiding := sheltering()
	for agent in agents:
		_phase_tally[agent.phase] = int(_phase_tally.get(agent.phase, 0)) + 1
	# An ant changes only its own phase here, so settling the previous one keeps
	# the tally exact without rescanning the colony for every resting ant.
	var previous: Dictionary = {}
	var counted_phase := ""
	for agent in ordered_agents:
		if not previous.is_empty():
			_recount_phase(counted_phase, previous.phase)
		previous = agent
		counted_phase = agent.phase
		if agent.phase in ["haul_outbound","haul_wait","haul_return"]:
			continue
		if agent.phase == "digging" and (active_job().is_empty() or work_priority("digging") == 0):
			agent.phase = "idle"
		if agent.phase == "farming" and not room_is_open(int(agent.slot)):
			_refund_farming_food(agent)
			agent.phase = "idle"
		if agent.phase == "processing" and processing_slot() < 0:
			raw_protein += float(agent.processing_amount)
			agent.processing_amount = 0.0
			agent.phase = "idle"
		if agent.phase == "cleaning" and refuse_slot() < 0:
			agent.phase = "idle"
		if agent.phase == "nursing" and (brood.is_empty() or not _nursing_site_valid(agent)):
			agent.phase = "idle"
		if agent.phase == "room_service" and not room_is_open(int(agent.slot)):
			agent.phase = "idle"
		if agent.phase == "tending_stock" and (not room_is_open(int(agent.slot)) or room_at(int(agent.slot)).get("kind", "") != "PANTRY_ROOM"):
			agent.phase = "idle"
		if agent.phase == "idle":
			_recount_phase(counted_phase, "idle")
			counted_phase = "idle"
			_assign_idle(agent)
		var manual_supplier: bool = assignment_manual and agent.cargo_kind != "care" and int(agent.get("assigned_room",-1)) >= 0 and assignment_room_kind(agent) == "PANTRY_ROOM" and int(agent.slot) == int(agent.assigned_room)
		if ((work_priority("foraging") == 0 and not manual_supplier) or hiding) and not agent.get("expedition", false) and agent.phase in ["outbound", "collect", "carcass_outbound", "carcass_collect"]:
			agent.phase = "return"
		if agent.phase == "digging":
			if int(agent.get("work_job", -1)) != work_key():
				agent["work_job"] = work_key()
				agent["work_delay"] = _work_arrival_delay(int(agent.slot))
			else:
				agent["work_delay"] = roundf(maxf(0.0, float(agent.get("work_delay", 0.0)) - STEP * condition_speed()) * 1000000.0) / 1000000.0
		else:
			agent["work_job"] = -1
			agent["work_delay"] = 0.0
		if agent.phase in ["processing", "cleaning", "nursing", "guarding", "tending_stock", "room_service", "mining_outbound", "farming"] and float(agent.get("task_delay", 0)) > 0:
			agent.task_delay = roundf(maxf(0.0, float(agent.task_delay) - STEP * condition_speed()) * 1000000.0) / 1000000.0
			continue
		if agent.phase not in ["processing", "cleaning", "nursing", "guarding", "tending_stock", "room_service", "mining_outbound", "farming"]:
			agent["task_delay"] = 0.0
		match agent.phase:
			"spoil":
				_tick_spoil(agent)
			"outbound", "carcass_outbound":
				agent.travel = roundf(minf(1.0, agent.travel + WALK_SPEED * condition_speed() * STEP / worker_route_length(agent)) * 1000000.0) / 1000000.0
				if agent.travel >= 1:
					agent.phase = "combat" if agent.get("expedition", false) else ("carcass_collect" if agent.cargo_kind == "protein" else "collect")
					agent.timer = PLANT_CARE_TIME if agent.cargo_kind == "care" else 1.5
			"collect", "carcass_collect":
				agent.timer = maxf(0.0, agent.timer - STEP)
				if agent.timer <= 0:
					if agent.phase == "carcass_collect":
						# A newer corpse cannot refill an older carrier's pickup site.
						var same_site := Vector2(agent.carcass_x, agent.carcass_y).distance_to(carcass_position) < 0.01
						agent.cargo = minf(cargo_capacity(agent), carcass_remaining) if same_site else 0.0
						carcass_remaining -= agent.cargo
					elif agent.cargo_kind == "care":
						var plant := surface_site_at(int(agent.forage_site))
						if not plant.is_empty() and float(plant.remaining) <= 0:
							plant.regrow_clock = maxf(0.0, float(plant.regrow_clock) - PLANT_CARE_BONUS)
						_no_plant_care = false
					else:
						var site := surface_site_at(maxi(0,int(agent.get("forage_site",0))))
						agent.cargo = minf(cargo_capacity(agent),float(site.get("remaining",0)))
						# An empty trip must not restart the plant's recovery.
						if agent.cargo > 0:
							site.remaining -= agent.cargo
							if site.remaining <= 0 and int(site.id) != RAIN_SEED_SITE_ID:
								site.regrow_clock = SITE_REGROW_DELAY
								_no_plant_care = false
					agent.phase = "return"
			"return":
				agent.travel = roundf(maxf(0.0, agent.travel - WALK_SPEED * condition_speed() * STEP / worker_route_length(agent)) * 1000000.0) / 1000000.0
				if agent.travel <= 0:
					agent.phase = "deliver"
					agent.timer = 0.75
			"deliver":
				agent.timer = maxf(0.0, agent.timer - STEP)
				if agent.timer <= 0:
					if agent.cargo_kind == "protein":
						raw_protein += agent.cargo
						agent.cargo = 0.0
					else:
						_deposit_plant_food(agent)
					if agent.cargo <= 0:
						agent.phase = "idle"
						if agent.cargo_kind == "care":
							agent.cargo_kind = "plant"
			"farming":
				_tick_farming(agent)
			"processing":
				agent.timer = maxf(0.0, agent.timer - STEP * condition_speed())
				if agent.timer <= 0:
					var amount := minf(agent.processing_amount, maxf(0.0, food_capacity() - food))
					food += amount
					protein_food += amount
					delivered += amount
					agent.processing_amount -= amount
					waste += amount * 0.20
					if agent.processing_amount <= 0.000001:
						agent.processing_amount = 0.0
						agent.phase = "idle"
			"nursing", "guarding", "tending_stock":
				agent.timer = maxf(0.0, agent.timer - STEP * condition_speed())
				if agent.timer <= 0:
					if agent.phase == "tending_stock":
						stock_tended_at = elapsed
						agent.phase = "idle"
					elif not _continue_station(agent):
						agent.phase = "idle"
			"room_service":
				agent.timer = maxf(0.0,agent.timer - STEP * condition_speed())
				if agent.timer <= 0:
					agent.phase = "idle"
			"mining_outbound", "mining_collect", "mining_return":
				_tick_mining(agent)
			"cleaning":
				agent.timer = maxf(0.0, agent.timer - STEP * condition_speed())
				if agent.timer <= 0:
					waste = maxf(0.0, waste - 1.0)
					agent.phase = "idle"

	_topology_frozen = false
	_no_plant_care = false
	_limit_cache.clear()
	_phase_tally.clear()
	_assignment_counts.clear()
	_supply_cache.clear()

func plan_room(kind: String, slot: int, parent: int = -2) -> bool:
	if kind not in ROOM_TYPES or rooms.size() >= MAX_ROOMS or slot < 0 or slot >= MapLayout.SLOT_COUNT or not room_at(slot).is_empty():
		return false
	if food < room_food_cost(kind):
		return false
	if parent == -2:
		parent = _choose_parent(slot)
	if parent == -2 or not room_is_open(parent) or not MapLayout.can_connect(parent, slot):
		return false
	var room := {"kind": kind, "slot": slot, "parent": parent, "progress": 0.0, "rock_cut": false}
	_reserve_room_food(room)
	rooms.append(room)
	refresh_topology()
	return true

func active_job() -> Dictionary:
	var index := active_room()
	if index >= 0:
		var room: Dictionary = rooms[index]
		return {"type": "room", "slot": int(room.slot), "source": room_parent(room), "progress": room.progress, "kind": room.kind, "removing": is_removing(room), "rock_cut": room.get("rock_cut",false)}
	for connection in connections:
		if connection.progress < 1 or is_removing(connection):
			return {"type": "connection", "slot": int(connection.b), "source": int(connection.a), "a": int(connection.a), "b": int(connection.b), "progress": connection.progress, "kind": "TUNNEL", "removing": is_removing(connection), "rock_cut": connection.get("rock_cut",false)}
	return {}

static func connection_work_key(a: int, b: int) -> int:
	return QUEEN_CONNECTION_JOB_BASE + maxi(a,b) if mini(a,b) == -1 else CONNECTION_JOB_BASE + mini(a,b) * MAX_ROOM_ID + maxi(a,b)

func work_key() -> int:
	var job := active_job()
	if job.is_empty():
		return -1
	return int(job.slot) if job.type == "room" else connection_work_key(int(job.a),int(job.b))

func work_path() -> PackedVector2Array:
	var job := active_job()
	if job.is_empty():
		return PackedVector2Array([MapLayout.HUB])
	var route := room_access_path(int(job.source))
	var segment := room_segment(int(job.slot)) if job.type == "room" else connection_path(int(job.a), int(job.b))
	return _append_path(route, segment)

func work_entry_distance() -> float:
	var job := active_job()
	if job.is_empty():
		return 0.0
	var segment := room_segment(int(job.slot)) if job.type == "room" else connection_path(int(job.a), int(job.b))
	return maxf(0.0, _path_length(work_path()) - _path_length(segment))

func _work_arrival_delay(source: int) -> float:
	var origin := room_access_path(source) if source >= 0 else PackedVector2Array([MapLayout.HUB, storage_position(-1)])
	var route := work_path()
	var shared := 0.0
	var job := active_job()
	var limit := work_entry_distance()
	var chamber_approach := 0.0
	if not job.is_empty() and job.removing:
		# Backfilling starts at the far end of an existing passage/chamber.
		# Reaching its entrance alone is not reaching the first working face.
		limit = _path_length(route)
		if job.type == "room":
			chamber_approach = maxf(0.0, storage_position(int(job.slot)).distance_to(work_front()) - 8.0)
	for index in range(1, mini(origin.size(), route.size())):
		if not origin[index].is_equal_approx(route[index]):
			break
		shared += origin[index - 1].distance_to(origin[index])
		if shared >= limit:
			shared = limit
			break
	return roundf((maxf(0.0, _path_length(origin) + limit - shared * 2 + chamber_approach) / WALK_SPEED + 1.5) * 1000000.0) / 1000000.0

func work_front() -> Vector2:
	return work_front_at()

func work_front_at(progress: float = -1.0) -> Vector2:
	var job := active_job()
	if job.is_empty():
		return MapLayout.HUB
	if progress < 0:
		progress = float(job.progress)
	if job.type == "room" and progress > 0.45:
		if work_hits_rock(progress):
			return _rock_face_point
		return NestArt.excavation_front(storage_position(int(job.slot)), progress, str(job.kind))
	var segment := room_segment(int(job.slot)) if job.type == "room" else connection_path(int(job.a), int(job.b))
	return NestArt.point_along(segment, progress / 0.45 if job.type == "room" else progress)

func work_duration() -> float:
	var job := active_job()
	if job.is_empty():
		return 24.0
	if job.type == "room":
		if job.kind == ROOT_HOLLOW and not job.removing:
			return maxf(10.0, _path_length(room_segment(int(job.slot))) / 12.0)
		if int(job.slot) >= MapLayout.SLOT_COUNT:
			return maxf(24.0,_path_length(room_segment(int(job.slot))) / 5.0)
		return maxf(24.0, _path_length(room_segment(int(job.slot))) / 11.25) if job.removing else 24.0
	var divisor := 14.0 if int(job.b) >= MapLayout.SLOT_COUNT else 20.0
	return maxf(8.0, _path_length(connection_path(int(job.a), int(job.b))) / divisor)

func work_hits_rock(progress: float = -1.0) -> bool:
	var job := active_job()
	if job.is_empty() or job.removing or not job.get("rock_cut",false):
		return false
	if progress < 0:
		progress = float(job.progress)
	var key := work_key()
	if _rock_face_job == key and _rock_face_progress == progress:
		return _rock_face_result
	_rock_face_job = key
	_rock_face_progress = progress
	_rock_face_result = false
	if job.type == "room" and progress >= 0.45:
		var shape := NestArt.outline(str(job.kind), room_center(int(job.slot)), clampf((progress-0.45)/0.55,0,1))
		for point in shape:
			if MapLayout.point_in_rock(point,10.0):
				_rock_face_point = point
				_rock_face_result = true
				break
	else:
		var path := room_segment(int(job.slot)) if job.type == "room" else connection_path(int(job.a),int(job.b))
		_rock_face_point = NestArt.point_along(path,progress/0.45 if job.type == "room" else progress)
		_rock_face_result = MapLayout.point_in_rock(_rock_face_point,12.0)
	return _rock_face_result

func _arrived_miners() -> int:
	var count := 0
	var key := work_key()
	for agent in agents:
		if agent.phase == "digging" and agent.get("caste","worker") == "miner" and int(agent.get("work_job",-1)) == key and float(agent.get("work_delay",0)) <= 0:
			count += 1
	return count

func _rock_limited_amount(amount: float) -> float:
	# Do not let a soil-speed tick open the next slice of stone before a Miner
	# arrives. Sampling progress also covers growing chamber walls, not just a
	# tunnel endpoint. Rock jobs use the same persisted progress as their floor.
	var job := active_job()
	if job.is_empty() or job.removing or not job.get("rock_cut",false) or _arrived_miners() > 0:
		return amount
	var current := float(job.progress)
	var steps := maxi(1,ceili(amount/0.001))
	for i in range(steps+1):
		var next := minf(1,current+amount*float(i)/steps)
		if work_hits_rock(next):
			return maxf(0,next-current)
	return amount

func excavation_power() -> float:
	var power := 0.0
	var stone := work_hits_rock()
	for agent in agents:
		if agent.phase == "digging" and int(agent.get("work_job", -1)) == work_key() and float(agent.get("work_delay", 0)) <= 0:
			if stone:
				power += 0.25 if agent.get("caste","worker") == "miner" else 0.0
			else:
				power += 1.5 if agent.get("caste", "worker") == "digger" else 1.0
	return power

func excavation_volume() -> float:
	return excavated_volume()

func _excavation_amount(base: float, remaining: float, volume: float) -> float:
	# Bound both ordinary progress and its possible lining bonus before clay is
	# charged. A blocked stone face cannot consume lining for unperformed work.
	var allowed := minf(remaining,_rock_limited_amount(base*1.2))
	return _lined_amount(base,allowed,volume)

func _lined_amount(base: float, remaining: float, volume: float) -> float:
	var amount := minf(base, remaining)
	var extra := minf(base * 0.2, maxf(0.0, remaining - amount))
	var rate := maxf(0.001, volume) * 5.0
	# Every accelerated unit consumes clay. A partial last lining cannot grant
	# an entire faster tick and no clay is charged for an already finished job.
	var accelerated := minf(extra, clay_stock / rate)
	var used := minf(clay_stock,accelerated * rate)
	clay_stock = maxf(0.0,clay_stock-used)
	lining_spent += used
	return amount + accelerated

func working_diggers() -> int:
	var count := 0
	for agent in agents:
		if agent.phase == "digging" and int(agent.get("work_job", -1)) == work_key() and float(agent.get("work_delay", 0.0)) <= 0:
			count += 1
	return count

func active_room() -> int:
	for i in rooms.size():
		if is_removing(rooms[i]) or rooms[i].progress < 1.0:
			return i
	return -1

func diggers() -> int:
	var count := 0
	for agent in agents:
		if agent.phase == "digging":
			count += 1
	return count

func completed(kind: String) -> int:
	var count := 0
	for room in rooms:
		if room.kind == kind and room.progress >= 1.0 and not is_removing(room):
			count += 1
	return count

func excavated_volume() -> float:
	var volume := founding_progress * 0.3 + retired_excavation
	for room in rooms:
		volume += room.progress * room_volume(room.kind)
	for connection in connections:
		volume += connection.progress * 0.25
	return volume

func mound_volume() -> float:
	var loose := spoil_pending
	for agent in agents:
		if agent.phase == "spoil":
			loose += float(agent.cargo)
	return maxf(0, excavated_volume() - loose)

static func spoil_surface_path() -> PackedVector2Array:
	var route := PackedVector2Array([MapLayout.HUB])
	route.append_array(NestArt.surface_tunnel())
	route.append(SPOIL_PILE)
	return route

func _load_spoil(progress: float) -> void:
	var job := active_job()
	if job.is_empty() or job.removing or spoil_pending <= 0.000001:
		return
	var key := work_key()
	for agent in agents:
		if agent.phase != "digging" or agent.work_job != key or agent.work_delay > 0:
			continue
		var route := work_path()
		var length := _path_length(route)
		var entry := work_entry_distance()
		var fraction := clampf(progress / 0.45 if job.type == "room" else progress, 0, 1)
		var pickup := maxf(entry, lerpf(entry, length, fraction) - 10.0) if fraction < 1.0 or job.type == "connection" else length
		var prefix := PackedVector2Array([route[0]])
		for i in range(1, route.size()):
			var step := route[i - 1].distance_to(route[i])
			if pickup < step:
				prefix.append(route[i - 1].lerp(route[i], pickup / step))
				break
			prefix.append(route[i])
			pickup -= step
		agent["spoil_path"] = _save_path(prefix)
		agent.cargo = minf(cargo_capacity(agent), spoil_pending)
		spoil_pending -= float(agent.cargo)
		agent.cargo_kind = "soil"
		agent.phase = "spoil"
		agent.travel = 0.0
		agent.timer = 1.0
		agent.work_job = -1
		agent.work_delay = 0.0
		agent.slot = -1
		return

func _tick_spoil(agent: Dictionary) -> void:
	var surface := _path_length(spoil_surface_path())
	var distance := surface + _path_length(_pack_path(agent.spoil_path))
	if agent.travel < 1.0:
		var limit := 1.0 - 34.0 / distance if sheltering() else 1.0
		var next := roundf((agent.travel + WALK_SPEED * condition_speed() * STEP / distance) * 1000000.0) / 1000000.0
		agent.travel = maxf(agent.travel, minf(limit, next))
		return
	if sheltering():
		return
	agent.timer = maxf(0, agent.timer - STEP)
	if agent.timer <= 0.0:
		agent.cargo = 0.0
		agent.cargo_kind = "plant"
		agent.erase("spoil_path")
		agent.phase = "idle"
		var job := active_job()
		if not job.is_empty() and work_priority("digging") > 0 and diggers() < 2 and (not work_hits_rock() or agent.caste == "miner"):
			agent.phase = "digging"
			agent.work_job = work_key()
			var entry := work_entry_distance()
			var fraction := clampf(float(job.progress) / 0.45 if job.type == "room" else float(job.progress), 0, 1)
			var route := lerpf(entry, _path_length(work_path()), fraction)
			if job.type == "room" and fraction >= 1.0:
				route += room_center(int(job.slot)).distance_to(work_front())
			agent.work_delay = roundf(((surface + route) / WALK_SPEED + 1.5) * 1000000.0) / 1000000.0

func food_capacity() -> float:
	return 40.0 + completed("PANTRY_ROOM") * 80.0

func population_capacity() -> int:
	var living := completed("LIVING_ROOM")
	return 8 if living == 0 else mini(MAX_POPULATION,50+(living-1)*25)

func _observe_quests() -> void:
	# Every achievement is remembered even when it happened before its guide
	# card, or a chamber/ant was later lost. Reading a guide never grants money.
	var open_counts: Dictionary = {}
	var counted_rooms := false
	for index in QUESTS.size():
		var quest: Dictionary = QUESTS[index]
		if int(quest_progress[index]) >= int(quest.target):
			continue
		var value := 0
		match str(quest.metric):
			"founding": value = 1 if chamber_ready else 0
			"workers": value = workers
			"delivered": value = int(floor(delivered))
			"harvested": value = fungus_harvested
			"miner":
				for ant in agents:
					if ant.get("caste","worker") == "miner":
						value = 1
						break
			"room":
				if not counted_rooms:
					for room in rooms:
						if float(room.progress) >= 1.0 and not is_removing(room):
							open_counts[room.kind] = int(open_counts.get(room.kind,0))+1
					counted_rooms = true
				value = int(open_counts.get(quest.room,0))
		quest_progress[index] = maxi(int(quest_progress[index]),mini(int(quest.target),value))

func _quest_entry(index: int) -> Dictionary:
	var quest: Dictionary = QUESTS[index]
	var complete := int(quest_progress[index]) >= int(quest.target)
	return {"id":str(quest.id),"title_key":"QUEST_"+str(quest.id).to_upper()+"_TITLE", "body_key":"QUEST_"+str(quest.id).to_upper()+"_BODY",
		"progress":int(quest_progress[index]),"target":int(quest.target),"reward":int(quest.reward),"completed":complete,"claimed":index<quest_claimed,
		"index":index,"total":QUESTS.size(),"all_claimed":false,"can_claim":index==quest_claimed and complete and fungus+int(quest.reward)<=MAX_FUNGUS}

func quest_status() -> Dictionary:
	_observe_quests()
	if quest_claimed < QUESTS.size():
		return _quest_entry(quest_claimed)
	return {"id":"","title_key":"QUEST_ALL_TITLE","body_key":"QUEST_ALL_BODY","progress":0,"target":0,"reward":0,
		"completed":true,"claimed":true,"index":QUESTS.size(),"total":QUESTS.size(),"all_claimed":true,"can_claim":false}

func quest_list() -> Array:
	_observe_quests()
	var entries: Array = []
	for index in QUESTS.size():
		entries.append(_quest_entry(index))
	return entries

func claim_quest() -> bool:
	var current := quest_status()
	if not current.can_claim:
		return false
	fungus += int(current.reward)
	quest_claimed += 1
	return true

func bonus_quest_status() -> Dictionary:
	var complete := carcasses_delivered >= 1
	return {"id":"forest_bounty", "title_key":"QUEST_FOREST_BOUNTY_TITLE", "body_key":"QUEST_FOREST_BOUNTY_BODY",
		"progress":mini(1,carcasses_delivered), "target":1, "reward":3, "completed":complete,
		"claimed":bounty_claimed, "can_claim":complete and not bounty_claimed and fungus+3<=MAX_FUNGUS}

func claim_bonus_quest() -> bool:
	var bonus := bonus_quest_status()
	if not bonus.can_claim:
		return false
	fungus += int(bonus.reward)
	bounty_claimed = true
	return true


func advance(delta: float) -> void:
	accumulator += delta
	while accumulator >= STEP:
		accumulator -= STEP
		before_tick.emit()
		tick()

func tick() -> void:
	elapsed += STEP
	_tick_rain_seeds()
	if not chamber_ready:
		founding_elapsed = minf(FOUNDING_DURATION, founding_elapsed + STEP)
		founding_progress = founding_elapsed / FOUNDING_DURATION
		chamber_ready = founding_elapsed >= FOUNDING_DURATION
		if chamber_ready:
			# The first clutch follows settling; later eggs retain the normal rhythm.
			lay_clock = 6.0
		_observe_quests()
		return
	tick_conditions()
	tick_workers()
	tick_danger()
	# Material is excavated only after assigned workers have reached the site.
	var job := active_job()
	var available := excavation_power()
	var completed_job := false
	if not job.is_empty() and available > 0:
		if job.type == "room":
			var active := active_room()
			var room: Dictionary = rooms[active]
			if is_removing(room):
				var removed := minf(room.progress, STEP * available * condition_speed() / work_duration())
				room.progress -= removed
				retired_excavation += removed * room_volume(room.kind)
				if room.progress <= 0:
					rooms.remove_at(active)
					completed_job = true
			else:
				var volume := room_volume(room.kind)
				var dug := _excavation_amount(STEP * available * condition_speed() / work_duration(), 1.0 - room.progress, volume)
				var progress := minf(1.0, room.progress + dug)
				completed_job = progress >= 1.0
				if completed_job:
					room.erase("food_paid")
				spoil_pending += dug * volume
				if spoil_pending >= SPOIL_BATCH or completed_job:
					_load_spoil(progress)
				room.progress = progress
		else:
			for connection_index in connections.size():
				var connection: Dictionary = connections[connection_index]
				if int(connection.a) != int(job.a) or int(connection.b) != int(job.b):
					continue
				var amount := STEP * available * condition_speed() / work_duration()
				if is_removing(connection):
					amount = minf(amount, connection.progress)
					connection.progress -= amount
					retired_excavation += amount * 0.25
					if connection.progress <= 0:
						connections.remove_at(connection_index)
						completed_job = true
				else:
					var dug := _excavation_amount(amount, 1.0 - connection.progress, 0.25)
					var progress := minf(1.0, connection.progress + dug)
					completed_job = progress >= 1.0
					spoil_pending += dug * 0.25
					if spoil_pending >= SPOIL_BATCH or completed_job:
						_load_spoil(progress)
					if completed_job:
						_open_connection(connection)
					else:
						connection.progress = progress
				break
		if completed_job:
			# The next trip begins where the worker actually finished this job,
			# allowing a nearby side passage without an artificial storage detour.
			for agent in agents:
				if agent.phase == "digging":
					agent.slot = int(job.source) if job.removing else int(job.slot)
					agent.phase = "idle"
					agent.work_job = -1
					agent.work_delay = 0.0
		refresh_topology()
	# Founding queen uses finite reserves; workers later supply the colony.
	_consume_food(STEP * food_upkeep())
	lay_clock += STEP * laying_speed()
	if not can_raise_caste(selected_brood_caste):
		selected_brood_caste = "worker"
	var egg_cost := brood_caste_cost(selected_brood_caste)
	if lay_clock >= LAY_INTERVAL and brood.size() + workers < population_capacity() and food >= egg_cost:
		lay_clock = 0.0
		_consume_food(egg_cost)
		brood.append({"id": next_brood_id, "caste": selected_brood_caste, "stage": 0, "age": 0.0})
		next_brood_id += 1
	for i in range(brood.size() - 1, -1, -1):
		var item: Dictionary = brood[i]
		item.age += STEP * development_factor()
		if item.age >= brood_stage_duration(item):
			item.age = 0.0
			item.stage += 1
			if item.stage == 3:
				# Materialize legacy adults first, then bind this birth's caste to its
				# own new ID instead of allowing sync_agents to invent a worker.
				sync_agents()
				workers += 1
				_append_agent(str(item.get("caste", "worker")))
				brood.remove_at(i)
	_observe_quests()

func _deposit_plant_food(agent: Dictionary) -> void:
	var keep := _stored_worth(agent)
	var amount := minf(float(agent.cargo), maxf(0.0, food_capacity() - food) / keep)
	if amount <= 0.0:
		return
	var kind := carried_plant_kind(agent)
	var stored := amount * keep
	plant_food[kind] = float(plant_food.get(kind, 0.0)) + stored
	food += stored
	delivered += stored
	agent.cargo -= amount

func _consume_food(amount: float, reservation: Variant = null) -> void:
	var consumed := minf(food, maxf(0.0, amount))
	var protein_share := protein_food / maxf(food, 0.000001)
	var plants: Dictionary = {}
	if not plant_food.is_empty():
		plants = _take_plant_food(consumed * (1.0 - protein_share))
	food -= consumed
	var remaining_protein := clampf(protein_food - consumed * protein_share, 0.0, food)
	if reservation != null:
		reservation["amount"] = consumed
		reservation["protein"] = protein_food - remaining_protein
		reservation["plants"] = plants
	protein_food = remaining_protein

func plant_food_stocks() -> Dictionary:
	var known := 0.0
	var stocks := plant_food.duplicate()
	for amount in stocks.values():
		known += float(amount)
	# Founding supplies and old saves keep their familiar seed-heap appearance.
	stocks["seed"] = float(stocks.get("seed", 0.0)) + maxf(0.0, food - protein_food - known)
	return stocks

func _take_plant_food(amount: float) -> Dictionary:
	var used := {}
	var ratio := clampf(amount / maxf(food - protein_food, 0.000001), 0.0, 1.0)
	for kind in plant_food.keys():
		var portion := float(plant_food[kind]) * ratio
		if portion > 0:
			used[kind] = portion
			plant_food[kind] = maxf(0.0, float(plant_food[kind]) - portion)
			if plant_food[kind] <= 0.000001:
				plant_food.erase(kind)
	return used

func _refund_farming_food(agent: Dictionary) -> void:
	food += float(agent.get("farming_input", 0))
	_restore_plant_food(agent.get("farming_food", {}))
	agent.farming_input = 0.0
	agent.erase("farming_food")

func _restore_plant_food(used: Dictionary, fraction: float = 1.0) -> void:
	for kind in used:
		plant_food[kind] = float(plant_food.get(kind, 0.0)) + float(used[kind]) * fraction

static func _valid_plant_food(stock: Variant, available: float) -> bool:
	if not stock is Dictionary:
		return false
	var known := 0.0
	for kind in stock:
		var amount: Variant = stock[kind]
		if kind not in PLANT_FOOD_KINDS or not (amount is float or amount is int) or not is_finite(amount) or amount < 0:
			return false
		known += amount
	return known <= available + 0.000001

static func _valid_room_food_payment(receipt: Variant, kind: String) -> bool:
	if not receipt is Dictionary or not receipt.has_all(["amount", "protein", "plants"]):
		return false
	var amount := room_food_cost(kind)
	if amount <= 0.0 or not receipt.amount is float or receipt.amount != amount:
		return false
	if not receipt.protein is float or not is_finite(receipt.protein) or receipt.protein < 0.0 or receipt.protein > amount:
		return false
	return _valid_plant_food(receipt.plants, amount - receipt.protein)

func count_stage(stage: int) -> int:
	var count := 0
	for item in brood:
		if int(item.stage) == stage:
			count += 1
	return count

func _caste_snapshot(items: Array) -> Array:
	var result := items.duplicate(true)
	for item in result:
		if not item.has("caste"):
			item["caste"] = "worker"
		if item.has("phase"):
			if not item.has("assigned_room"):
				item["assigned_room"] = -1
			if not item.has("resource_id"):
				item["resource_id"] = -1
			if not item.has("forage_site"):
				item["forage_site"] = -1
			if not item.has("farming_input"):
				item["farming_input"] = 0.0
	return result

func _cut_snapshot(items: Array) -> Array:
	var result := items.duplicate(true)
	for item in result:
		if not item.has("rock_cut"):
			item.rock_cut = false
	return result

func snapshot(observe_quests: bool = true) -> Dictionary:
	if observe_quests:
		_observe_quests()
	return {"version": SAVE_VERSION, "encounter_seed": encounter_seed, "encounter_from": encounter_from, "carcass_haul":carcass_haul.duplicate(true),"carcasses_delivered":carcasses_delivered,"bounty_claimed":bounty_claimed,"quest_progress":quest_progress.duplicate(), "quest_claimed":quest_claimed, "fungus_harvested":fungus_harvested, "fungus": fungus, "surface_sites": surface_sites.duplicate(true), "elapsed": elapsed, "food": food, "workers": workers,
		"selected_brood_caste": selected_brood_caste,
		"plant_food": plant_food.duplicate(),
		"assignment_manual": assignment_manual, "resource_patches": resource_patches.duplicate(true), "clay_stock": clay_stock, "lining_spent": lining_spent,
		"brood": _caste_snapshot(brood), "chamber_ready": chamber_ready,
		"founding_progress": founding_progress, "founding_elapsed": founding_elapsed, "lay_clock": lay_clock,
		"gather_priority": gather_priority, "work_priorities": work_priorities.duplicate(), "stock_tended_at": stock_tended_at, "departure_clock": departure_clock, "rooms": _cut_snapshot(rooms), "connections": _cut_snapshot(connections),
		"agents": _caste_snapshot(agents), "next_agent_id": next_agent_id, "surface_food": surface_food, "delivered": delivered,
		"retired_excavation": retired_excavation, "spoil_pending": spoil_pending, "lost_workers": lost_workers, "attacked_cycle": attacked_cycle, "harmless_cycle": harmless_cycle,
		"saved_at": saved_at, "saved_paused": saved_paused, "hunger_time": hunger_time, "humidity": humidity,
		"starvation_clock": starvation_clock, "contact_time": contact_time,
		"enemy_health": enemy_health, "enemy_cycle": enemy_cycle, "defeated_predators": defeated_predators,
		"expedition_size": expedition_size,
		"next_brood_id": next_brood_id, "carcass_remaining": carcass_remaining,
		"carcass_x": carcass_position.x, "carcass_y": carcass_position.y, "carcass_cycle": carcass_cycle,
		"pending_carcasses": pending_carcasses.duplicate(true),
		"raw_protein": raw_protein, "protein_food": protein_food, "waste": waste}

func save_game(path: String = SAVE_PATH) -> Error:
	return write_snapshot_file(path, JSON.stringify(snapshot(), "", true, true))

static func write_snapshot_file(path: String, payload: String) -> Error:
	var temporary: = path + ".tmp"
	var expected: = payload.to_utf8_buffer()
	var file: = FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		var open_error: = FileAccess.get_open_error()
		DirAccess.remove_absolute(temporary)
		return open_error
	file.store_buffer(expected)
	file.flush()
	var result: = file.get_error()
	file.close()



	if result == OK:
		file = FileAccess.open(temporary, FileAccess.READ)
		if file == null:
			result = FileAccess.get_open_error()
		else:
			if file.get_length() != expected.size() or file.get_buffer(expected.size()) != expected:
				result = ERR_FILE_CANT_WRITE
			file.close()
	if result == OK:
		result = DirAccess.rename_absolute(temporary, path)
	if result != OK:
		DirAccess.remove_absolute(temporary)
	return result

static func _saved_floor_geometry(candidates: Array, edges: Array) -> Dictionary:
	var polygons: Array = [NestArt.royal_outline()]
	var passages: Array = []
	for room in candidates:
		if float(room.progress) < 1.0 or is_removing(room):
			continue
		var slot := int(room.slot)
		polygons.append(NestArt.outline(str(room.kind),MapLayout.position_for(slot,candidates)))
		var path: PackedVector2Array
		if room.has("path"):
			path = _pack_path(room.path)
		else:
			path = MapLayout.connection_path(int(room.parent),slot)
		if not path.is_empty():
			passages.append({"path":path,"bounds":_path_bounds(path).grow(7.0)})
	for edge in edges:
		if float(edge.progress) < 1.0 or is_removing(edge):
			continue
		var path := _pack_path(edge.path) if edge.has("path") else MapLayout.connection_path(int(edge.a),int(edge.b))
		if not path.is_empty():
			passages.append({"path":path,"bounds":_path_bounds(path).grow(7.0)})
	return {"polygons":polygons,"passages":passages}

static func _path_bounds(path: PackedVector2Array) -> Rect2:
	var bounds := Rect2(path[0],Vector2.ZERO)
	for point in path:
		bounds = bounds.expand(point)
	return bounds

static func _point_on_saved_floor(point: Vector2, floors: Dictionary) -> bool:
	for polygon in floors.polygons:
		if Geometry2D.is_point_in_polygon(point,polygon):
			return true
	for passage in floors.passages:
		if not passage.bounds.has_point(point):
			continue
		var path: PackedVector2Array = passage.path
		for i in range(1,path.size()):
			if Geometry2D.get_closest_point_to_segment(point,path[i-1],path[i]).distance_to(point) <= 6.0:
				return true
	return false

static func _resource_access_valid(patch: Dictionary, candidates: Array, floors: Dictionary) -> bool:
	if not patch.discovered:
		return true
	var slot := int(patch.access_slot)
	var open := false
	for room in candidates:
		if int(room.slot) == slot and float(room.progress) >= 1.0 and not is_removing(room):
			open = true
	if not open or patch.access_path.is_empty():
		return false
	var path := _pack_path(patch.access_path)
	var endpoint := Vector2(float(patch.x),float(patch.y))
	if path[0].distance_to(MapLayout.HUB) > 0.01 or path[-1].distance_to(endpoint) > 0.01:
		return false
	for i in range(1,path.size()):
		var steps := maxi(1,int(ceil(path[i-1].distance_to(path[i])/4.0)))
		for j in range(steps+1):
			if not _point_on_saved_floor(path[i-1].lerp(path[i],float(j)/steps),floors):
				return false
	return true

static func _valid_haul_data(data: Dictionary, floors: Dictionary) -> bool:
	if not data.carcasses_delivered is float or not is_finite(data.carcasses_delivered) or data.carcasses_delivered < 0 or data.carcasses_delivered != floor(data.carcasses_delivered) or data.carcasses_delivered > 1000000000:
		return false
	if not data.bounty_claimed is bool or (data.bounty_claimed and data.carcasses_delivered < 1) or not data.carcass_haul is Dictionary:
		return false
	var hauling_agents: Array = []
	for agent in data.agents:
		if agent.phase in ["haul_outbound","haul_wait","haul_return"]:
			hauling_agents.append(agent)
	if data.carcass_haul.is_empty():
		return hauling_agents.is_empty()
	var haul: Dictionary = data.carcass_haul
	if not haul.has_all(["phase","slot","serial","progress","timer","amount","path","ids"]) or haul.phase not in ["gathering","moving"]:
		return false
	for key in ["slot","serial","progress","timer","amount"]:
		if not haul[key] is float or not is_finite(haul[key]):
			return false
	if haul.slot < 0 or haul.slot >= MAX_ROOM_ID or haul.slot != floor(haul.slot) or haul.serial != data.carcasses_delivered+1 or haul.progress <= 0 or haul.progress > 1 or haul.timer < 0 or haul.timer > 2.5 or haul.amount <= 0 or haul.amount > 18 or absf(haul.amount-data.carcass_remaining) > 0.000001:
		return false
	var processor := false
	for room in data.rooms:
		if room.slot == haul.slot and room.kind == "PROCESSING_ROOM" and room.progress >= 1 and not is_removing(room):
			processor = true
	if not processor or not haul.ids is Array or haul.ids.size() > HAUL_TEAM_SIZE or haul.ids.size() != hauling_agents.size() or not _valid_path_points(haul.path) or haul.path.size() > 4096:
		return false
	var path := _pack_path(haul.path)
	var surface_start := _haul_surface_start(path, NestArt.surface_tunnel())
	if surface_start < 0:
		surface_start = _haul_surface_start(path, NestArt.legacy_surface_tunnel())
	if surface_start < 1 or path[0].distance_to(MapLayout.position_for(int(haul.slot),data.rooms)) > 0.01 or path[-1].distance_to(Vector2(data.carcass_x,data.carcass_y)) > 0.01 or _path_length_static(path) > 10000:
		return false
	# A new shortcut may have changed the current best route; the saved old
	# route is accepted only while every underground point is still open floor.
	for index in range(1,surface_start):
		var steps := maxi(1,ceili(path[index-1].distance_to(path[index])/4.0))
		for sample in range(steps+1):
			if not _point_on_saved_floor(path[index-1].lerp(path[index],float(sample)/steps),floors):
				return false
	var ids: Array = []
	var pulling := 0
	for id in haul.ids:
		if not id is float or not is_finite(id) or id != floor(id) or id < 1 or id in ids:
			return false
		ids.append(id)
		var found := false
		for agent in hauling_agents:
			if agent.id != id:
				continue
			if agent.slot != haul.slot or agent.expedition or agent.cargo != 0 or agent.cargo_kind != "protein" or agent.carcass_x != data.carcass_x or agent.carcass_y != data.carcass_y or agent.travel > haul.progress+0.000001:
				return false
			if agent.phase in ["haul_wait","haul_return"] and (absf(agent.travel-haul.progress)>0.000001 or agent.task_delay != 0):
				return false
			if agent.phase == "haul_return":
				pulling += 1
			if haul.phase == "gathering" and agent.phase == "haul_return":
				return false
			found = true
		if not found:
			return false
	return haul.phase != "moving" or pulling >= HAUL_MIN_ANTS

static func _haul_surface_start(path: PackedVector2Array, surface: PackedVector2Array) -> int:
	var start := path.size() - surface.size() - 1
	if start < 1 or path[start - 1].distance_to(MapLayout.HUB) > 0.01:
		return -1
	for index in surface.size():
		if path[start + index].distance_to(surface[index]) > 0.01:
			return -1
	return start

static func _path_length_static(path: PackedVector2Array) -> float:
	var distance := 0.0
	for i in range(1,path.size()):
		distance += path[i-1].distance_to(path[i])
	return distance

static func _valid_path_points(value: Variant) -> bool:
	if not value is Array or value.size() > 20000:
		return false
	for point in value:
		if not point is Array or point.size() != 2:
			return false
		for number in point:
			if not number is float or not is_finite(number):
				return false
		if point[0] < MapLayout.WORLD_LEFT or point[0] > MapLayout.WORLD_RIGHT or point[1] < MapLayout.WORLD_TOP or point[1] > MapLayout.WORLD_BOTTOM:
			return false
	return true

static func _valid_geometry_path(value: Variant, start: Vector2, finish: Vector2, candidates: Array, excluded: Array, allow_rock: bool = false) -> bool:
	if not _valid_path_points(value) or value.size() < 2:
		return false
	var path := _pack_path(value)
	return path[0].distance_to(start) < 0.01 and path[-1].distance_to(finish) < 0.01 and MapLayout.route_clear(path,candidates,excluded,allow_rock)

static func _saved_can_connect(a: int, b: int, candidates: Array, allow_rock: bool = false) -> bool:
	if a < -1 or b < 0 or a >= MAX_ROOM_ID or b >= MAX_ROOM_ID or a == b:
		return false
	if a >= 0 and a < MapLayout.SLOT_COUNT and b < MapLayout.SLOT_COUNT:
		return MapLayout.can_connect(a,b)
	if a == -1 and b < 3 and MapLayout.can_connect(a,b):
		return true
	return not MapLayout.route_between(MapLayout.position_for(a,candidates),MapLayout.position_for(b,candidates),candidates,[a,b],allow_rock).is_empty()

func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return false
	var version = data.get("version")
	if not version is float or not is_finite(version) or version != floor(version) or version < 1 or version > SAVE_VERSION:
		return false
	if not data.get("brood") is Array:
		return false
	if data.version >= 3 and not data.get("agents") is Array:
		return false
	# Migrations compare these names before the final semantic checks. Reject
	# malformed field types without Variant comparison errors or live mutation.
	for item in data.brood:
		if not item is Dictionary or (data.version >= 12 and not item.get("caste") is String):
			return false
	if data.version >= 2:
		if not data.get("rooms") is Array:
			return false
		for room in data.rooms:
			if not room is Dictionary or not room.get("kind") is String:
				return false
	if data.version >= 3:
		for agent in data.agents:
			if not agent is Dictionary or not agent.get("phase") is String:
				return false
			if data.version >= 8 and not agent.get("cargo_kind") is String:
				return false
			if data.version >= 12 and not agent.get("caste") is String:
				return false
	if data.version >= 12 and not data.get("selected_brood_caste") is String:
		return false
	if data.version == 1:
		data.rooms = []
	if data.version < 3:
		data.agents = []
		data.surface_food = 30.0
		data.delivered = 0.0
	if data.version < 4:
		data.retired_excavation = 0.0
		data.lost_workers = 0.0
		data.attacked_cycle = -1.0
	if data.version < 5:
		if not data.get("chamber_ready") is bool or not data.get("founding_progress") is float or not is_finite(data.founding_progress) or data.founding_progress < 0 or data.founding_progress > 1:
			return false
		# Older games already showed an open entrance. Continue their chamber
		# excavation rather than making the queen arrive on the surface again.
		data.founding_elapsed = FOUNDING_DURATION if data.chamber_ready else FOUNDING_APPROACH_DURATION + FOUNDING_TUNNEL_DURATION + data.founding_progress * FOUNDING_CHAMBER_DURATION
		data.founding_progress = data.founding_elapsed / FOUNDING_DURATION
	if data.version < 6:
		if not data.get("agents") is Array:
			return false
		data.next_agent_id = 1.0
		for agent in data.agents:
			if not agent is Dictionary:
				return false
			agent["id"] = data.next_agent_id
			data.next_agent_id += 1.0
	if data.version < 7:
		data.saved_at = 0.0
		data.saved_paused = false
		data.hunger_time = 0.0
		data.humidity = 0.55
		data.starvation_clock = 0.0
		data.contact_time = 0.0
		data.enemy_health = 12.0
		data.enemy_cycle = -1.0
		data.defeated_predators = 0.0
		data.expedition_size = 0.0
		for agent in data.agents:
			if not agent is Dictionary:
				return false
			agent["expedition"] = false
	if data.version < 8:
		data.next_brood_id = 1.0
		for item in data.brood:
			if not item is Dictionary:
				return false
			item["id"] = data.next_brood_id
			data.next_brood_id += 1.0
		data.carcass_remaining = 0.0
		data.carcass_x = 0.0
		data.carcass_y = 0.0
		data.carcass_cycle = -1.0
		data.pending_carcasses = []
		data.raw_protein = 0.0
		data.protein_food = 0.0
		data.waste = 0.0
		for agent in data.agents:
			if not agent is Dictionary:
				return false
			agent["cargo_kind"] = "plant"
			agent["carcass_x"] = SURFACE_FOOD.x
			agent["carcass_y"] = SURFACE_FOOD.y
			agent["processing_amount"] = 0.0
	if data.version < 9:
		if not data.get("rooms") is Array:
			return false
		for room in data.rooms:
			if not room is Dictionary or not room.get("slot") is float or not is_finite(room.slot) or room.slot != floor(room.slot):
				return false
			room["parent"] = float(MapLayout.branch_parent(int(room.slot)))
		data.connections = []
		for agent in data.agents:
			if not agent is Dictionary:
				return false
			agent["work_job"] = -1.0
			agent["work_delay"] = 0.0
	if data.version < 10:
		data.work_priorities = {"digging": 1.0, "foraging": 1.0 if data.get("gather_priority", true) else 0.0, "nursing": 1.0, "processing": 1.0, "guarding": 0.0}
		data.stock_tended_at = -30.0
		for agent in data.agents:
			if not agent is Dictionary:
				return false
			agent["task_delay"] = 0.0
	if data.version < 11:
		data.departure_clock = 0.0
	if data.version < 12:
		data.selected_brood_caste = "worker"
		for item in data.brood:
			if not item is Dictionary:
				return false
			item["caste"] = "worker"
		for agent in data.agents:
			if not agent is Dictionary:
				return false
			agent["caste"] = "worker"
			# v9–11 corridor IDs used a nine-column map. Decode that format
			# before applying current map bounds, rather than changing the job.
			if agent.get("work_job") is float and is_finite(agent.work_job) and agent.work_job >= 9 and agent.work_job < 100:
				return false
			if agent.get("work_job") is float and is_finite(agent.work_job) and agent.work_job >= 100 and agent.work_job == floor(agent.work_job):
				var old_key := int(agent.work_job) - 100
				var old_a := old_key / 9
				var old_b := old_key % 9
				if old_a < 0 or old_a >= old_b or old_b >= 9 or not MapLayout.can_connect(old_a, old_b):
					return false
				agent.work_job = float(100 + old_a * MapLayout.SLOT_COUNT + old_b)
	if data.version < 13:
		data.assignment_manual = false
		data.resource_patches = DEFAULT_RESOURCE_PATCHES.duplicate(true)
		data.clay_stock = 0.0
		data.lining_spent = 0.0
		for patch in data.resource_patches:
			for key in ["id","access_slot"]:
				patch[key] = float(patch[key])
		for agent in data.agents:
			agent["assigned_room"] = -1.0
			agent["resource_id"] = -1.0
			if agent.get("work_job") is float and is_finite(agent.work_job) and agent.work_job >= 100 and agent.work_job == floor(agent.work_job):
				var encoded := int(agent.work_job) - 100
				var source := encoded / MapLayout.SLOT_COUNT
				var target := encoded % MapLayout.SLOT_COUNT
				if source < 0 or source >= target or target >= MapLayout.SLOT_COUNT or not MapLayout.can_connect(source,target):
					return false
				agent.work_job = float(CONNECTION_JOB_BASE + source * MAX_ROOM_ID + target)
	if data.version < 14:
		data.fungus = 12.0
		data.surface_sites = DEFAULT_SURFACE_SITES.slice(0, RAIN_SEED_SITE_ID).duplicate(true)
		for site in data.surface_sites:
			site.remaining = 0.0
			site.regrow_clock = SITE_REGROW_DELAY
		if not data.get("surface_food") is float or not is_finite(data.surface_food) or data.surface_food < 0 or data.surface_food > 60:
			return false
		data.surface_sites[0].capacity = maxf(18.0,data.surface_food)
		data.surface_sites[0].remaining = data.surface_food
		data.surface_sites[0].regrow_clock = 0.0 if data.surface_food > 0 else SITE_REGROW_DELAY
		for room in data.rooms:
			if not room is Dictionary or room.get("kind") == "FUNGUS_FARM":
				return false
			room.fungus_paid = 0.0
		for agent in data.agents:
			agent.forage_site = 0.0 if not agent.get("expedition",false) and agent.get("cargo_kind") == "plant" and agent.phase in ["outbound","collect","return","deliver"] else -1.0
			agent.farming_input = 0.0
	if data.version < 16:
		data.quest_progress = []
		data.quest_progress.resize(QUESTS.size())
		data.quest_progress.fill(0.0)
		data.quest_claimed = 0.0
		data.fungus_harvested = 0.0
	if data.version < 17:
		data.carcass_haul = {}
		data.carcasses_delivered = 0.0
		data.bounty_claimed = false
	if data.version < 18:
		if not data.get("surface_sites") is Array:
			return false
		for site in data.surface_sites:
			if not site is Dictionary:
				return false
			site.priority = 1.0
	# The two branches released different v19 and v20 schemas.
	var has_encounters: bool = data.has("encounter_seed") or data.has("encounter_from") or data.has("harmless_cycle")
	var claude_v20: bool = data.version == 20 and has_encounters
	if data.version < 19 or (data.version == 19 and not data.has("spoil_pending")) or (claude_v20 and not data.has("spoil_pending")):
		data.spoil_pending = 0.0
	if data.version < 22 and data.get("surface_sites") is Array and data.surface_sites.size() == RAIN_SEED_SITE_ID:
		data.surface_sites.append(DEFAULT_SURFACE_SITES[RAIN_SEED_SITE_ID].duplicate(true))
	if data.version < 20 or claude_v20:
		if not data.get("resource_patches") is Array:
			return false
		if not data.resource_patches.any(func(patch): return patch is Dictionary and patch.get("id") == ROOT_SEED_CACHE_ID):
			var patch := ROOT_SEED_PATCH.duplicate(true)
			patch.id = float(patch.id)
			patch.access_slot = float(patch.access_slot)
			data.resource_patches.append(patch)
	if not data.has("plant_food") and data.version < SAVE_VERSION:
		data.plant_food = {}
	if data.version < SAVE_VERSION and not claude_v20:
		if not data.get("elapsed") is float or not is_finite(data.elapsed):
			return false
		# The current visit keeps its spider and timing. Varied visits follow it.
		data.encounter_seed = float(hash(data.elapsed) & 0x7fffffff)
		data.encounter_from = maxf(1.0, floorf((data.elapsed - DANGER_START) / DANGER_INTERVAL) + 1.0)
		data.harmless_cycle = -1.0
	for key in snapshot(false):
		if not data.has(key):
			return false
	for key in ["encounter_seed", "encounter_from"]:
		if not data[key] is float or data[key] < 0 or data[key] > 0x7fffffff or data[key] != floorf(data[key]):
			return false
	if data.version < 15:
		if not data.rooms is Array or not data.connections is Array:
			return false
		for room in data.rooms:
			if not room is Dictionary:
				return false
			room.rock_cut = false
		for edge in data.connections:
			if not edge is Dictionary:
				return false
			edge.rock_cut = false
	if data.version < 15 and (data.selected_brood_caste == "miner" or data.brood.any(func(item): return item is Dictionary and item.get("caste") == "miner") or data.agents.any(func(agent): return agent is Dictionary and agent.get("caste") == "miner")):
		return false
	if not data.quest_progress is Array or data.quest_progress.size() != QUESTS.size():
		return false
	for key in ["quest_claimed","fungus_harvested"]:
		if not data[key] is float or not is_finite(data[key]) or data[key] < 0 or data[key] != floor(data[key]):
			return false
	if data.quest_claimed > QUESTS.size() or data.fungus_harvested > 1000000000:
		return false
	for index in QUESTS.size():
		var progress = data.quest_progress[index]
		if not progress is float or not is_finite(progress) or progress < 0 or progress != floor(progress) or progress > int(QUESTS[index].target):
			return false
		if index < int(data.quest_claimed) and progress != int(QUESTS[index].target):
			return false
	if not data.fungus is float or not is_finite(data.fungus) or data.fungus != floor(data.fungus) or data.fungus < 0 or data.fungus > MAX_FUNGUS:
		return false
	if not data.surface_sites is Array or data.surface_sites.size() != DEFAULT_SURFACE_SITES.size():
		return false
	var site_ids: Array = []
	var surface_total := 0.0
	for site in data.surface_sites:
		if not site is Dictionary or not site.has_all(["id","kind","x","y","remaining","capacity","regrow_clock","priority"]):
			return false
		for key in ["id","x","y","remaining","capacity","regrow_clock"]:
			if typeof(site[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(site[key])):
				return false
		if typeof(site.priority) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(site.priority)) or float(site.priority) != floor(float(site.priority)) or site.priority < 0 or site.priority > 2:
			return false
		if site.id != floor(site.id) or site.id < 0 or site.id >= DEFAULT_SURFACE_SITES.size() or site.id in site_ids or site.kind not in PLANT_FOOD_KINDS or site.remaining < 0 or site.remaining > site.capacity or site.capacity < 1 or site.capacity > 64 or site.regrow_clock < 0 or site.regrow_clock > SITE_REGROW_DELAY:
			return false
		var expected: Dictionary = DEFAULT_SURFACE_SITES[int(site.id)]
		if site.x != expected.x or site.y != expected.y or site.kind != expected.kind or (site.remaining > 0 and site.regrow_clock != 0):
			return false
		if int(site.id) == RAIN_SEED_SITE_ID:
			if site.capacity != RAIN_SEED_AMOUNT or site.regrow_clock != 0:
				return false
			if site.remaining > 0 and (data.version < 22 or not data.elapsed is float or not is_finite(data.elapsed) or _rain_seed_time_remaining(data.elapsed) <= 0.0):
				return false
		site_ids.append(site.id)
		surface_total += float(site.remaining)
	if not data.surface_food is float or not is_equal_approx(surface_total,data.surface_food):
		return false
	if data.selected_brood_caste not in CASTES or (data.version < 13 and data.selected_brood_caste not in CASTES.slice(0,3)):
		return false
	if not data.brood is Array or data.brood.size() > (MAX_POPULATION if data.version >= 16 else 50) or not data.workers is float or not is_finite(data.workers) or data.workers != floor(data.workers) or data.workers < 0 or data.workers > (MAX_POPULATION if data.version >= 16 else 50):
		return false
	if data.version >= 16 and data.workers + data.brood.size() > MAX_POPULATION:
		return false
	for item in data.brood:
		if not item is Dictionary or not item.has_all(["id", "caste", "stage", "age"]) or item.caste not in CASTES or not item.stage is float or not is_finite(item.stage) or item.stage != floor(item.stage) or item.stage < 0 or item.stage > 2 or not item.age is float or not is_finite(item.age) or item.age < 0:
			return false
		if data.version < 13 and item.caste not in CASTES.slice(0,3):
			return false
	for key in ["elapsed", "food", "founding_progress", "founding_elapsed", "lay_clock"]:
		if not data[key] is float or not is_finite(data[key]) or data[key] < 0:
			return false
	if data.food > (MAX_ROOMS * 80.0 + 40.0 if data.version >= 13 else 1000.0) or data.founding_progress > 1 or data.founding_elapsed > FOUNDING_DURATION:
		return false
	if not data.chamber_ready is bool or not data.gather_priority is bool:
		return false
	if not data.rooms is Array or data.rooms.size() > MAX_ROOMS or (data.version < 8 and data.rooms.size() > 3):
		return false
	# Validate every candidate before a geometry helper examines neighbouring
	# rooms. A malformed later entry must never crash or mutate live state.
	for room in data.rooms:
		if not room is Dictionary or not room.has_all(["kind","slot","parent","progress"]):
			return false
		if not room.slot is float or not is_finite(room.slot) or room.slot != floor(room.slot) or room.slot < 0 or room.slot >= MAX_ROOM_ID:
			return false
		if room.slot >= MapLayout.SLOT_COUNT:
			if not room.has_all(["x","y","path"]) or not room.x is float or not room.y is float or not is_finite(room.x) or not is_finite(room.y) or room.x < MapLayout.WORLD_LEFT or room.x > MapLayout.WORLD_RIGHT or room.y < MapLayout.WORLD_TOP or room.y > MapLayout.WORLD_BOTTOM:
				return false
	var occupied: Array = []
	for room in data.rooms:
		if not room is Dictionary or not room.has_all(["kind", "slot", "parent", "progress"]):
			return false
		if not room.get("rock_cut",false) is bool:
			return false
		if room.kind not in ROOM_TYPES and room.kind != ROOT_HOLLOW:
			return false
		if room.kind == ROOT_HOLLOW and (data.version < 20 or room.slot < MapLayout.SLOT_COUNT or Vector2(room.x, room.y) != ROOT_HOLLOW_CENTER):
			return false
		if room.slot in occupied:
			return false
		if not room.progress is float or not is_finite(room.progress) or room.progress < 0 or room.progress > 1:
			return false
		if room.has("removing") and not room.removing is bool:
			return false
		if data.version < 8 and (room.slot >= 3 or room.kind not in ROOM_TYPES.slice(0, 3)):
			return false
		if data.version < 12 and (room.slot >= 9 or room.kind not in ROOM_TYPES.slice(0, 6)):
			return false
		if data.version < 13 and (room.slot >= MapLayout.SLOT_COUNT or room.kind == "MINE_ROOM"):
			return false
		if not room.parent is float or not is_finite(room.parent) or room.parent != floor(room.parent) or room.parent < -1 or room.parent >= MAX_ROOM_ID:
			return false
		if int(room.slot) < MapLayout.SLOT_COUNT:
			if room.has("x") or room.has("y") or not MapLayout.can_connect(int(room.parent),int(room.slot)):
				return false
		else:
			if not room.has_all(["x","y","path"]) or not room.x is float or not room.y is float or not is_finite(room.x) or not is_finite(room.y):
				return false
			if MapLayout.placement_error(Vector2(room.x,room.y),data.rooms,int(room.slot),room.get("rock_cut",false)) != "":
				return false
			if not _valid_geometry_path(room.path,MapLayout.position_for(int(room.parent),data.rooms),Vector2(room.x,room.y),data.rooms,[int(room.parent),int(room.slot)],room.get("rock_cut",false)):
				return false
		var paid = room.get("fungus_paid",0.0)
		if typeof(paid) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(paid)) or paid < 0 or paid != floor(paid) or paid > room_fungus_cost(room.kind):
			return false
		if data.version < 21:
			room.erase("food_paid")
		elif room.has("food_paid") and not _valid_room_food_payment(room.food_paid, room.kind):
			return false
		occupied.append(room.slot)
	if not data.agents is Array or data.agents.size() > int(data.workers):
		return false
	if not data.next_agent_id is float or not is_finite(data.next_agent_id) or data.next_agent_id != floor(data.next_agent_id) or data.next_agent_id < 1 or data.next_agent_id > 9007199254740991.0:
		return false
	var agent_ids: Array = []
	for agent in data.agents:
		if not agent is Dictionary or not agent.has_all(["id", "caste", "phase", "travel", "cargo", "slot", "timer", "expedition", "cargo_kind", "carcass_x", "carcass_y", "processing_amount", "work_job", "work_delay", "task_delay", "assigned_room", "resource_id", "forage_site", "farming_input"]):
			return false
		if not agent.id is float or not is_finite(agent.id) or agent.id != floor(agent.id) or agent.id < 1 or agent.id >= data.next_agent_id or agent.id in agent_ids:
			return false
		agent_ids.append(agent.id)
		if agent.caste not in CASTES or (data.version < 13 and agent.caste not in CASTES.slice(0,3)):
			return false

		if agent.phase not in ["idle", "digging", "spoil", "outbound", "collect", "return", "deliver", "combat", "carcass_outbound", "carcass_collect", "processing", "cleaning", "nursing", "guarding", "tending_stock", "room_service", "mining_outbound", "mining_collect", "mining_return", "farming", "haul_outbound", "haul_wait", "haul_return"] or not agent.expedition is bool:
			return false
		if data.version < 17 and agent.phase in ["haul_outbound","haul_wait","haul_return"]:
			return false
		if data.version < 10 and agent.phase in ["nursing", "guarding", "tending_stock"]:
			return false
		if data.version < 13 and agent.phase in ["room_service","mining_outbound","mining_collect","mining_return"]:
			return false
		for key in ["travel", "cargo", "timer", "slot", "carcass_x", "carcass_y", "processing_amount", "work_job", "work_delay", "task_delay", "assigned_room", "resource_id", "forage_site", "farming_input"]:
			if not agent[key] is float or not is_finite(agent[key]):
				return false
		if agent.travel < 0 or agent.travel > 1 or agent.cargo < 0 or agent.cargo > (3 if agent.caste == "carrier" else 2) or agent.timer < 0 or agent.slot < -1 or agent.slot >= MAX_ROOM_ID or agent.slot != floor(agent.slot):
			return false
		if agent.assigned_room < -1 or agent.assigned_room >= MAX_ROOM_ID or agent.assigned_room != floor(agent.assigned_room) or agent.resource_id < -1 or agent.resource_id != floor(agent.resource_id):
			return false
		if (data.version < 12 and agent.slot >= 9) or (data.version < 13 and (agent.slot >= MapLayout.SLOT_COUNT or agent.cargo > 2)):
			return false
		if agent.cargo_kind not in ["plant", "protein", "clay", "soil", "care"] or agent.processing_amount < 0 or agent.processing_amount > 2 or agent.carcass_x < 0 or agent.carcass_x > 520 or agent.carcass_y < 190 or agent.carcass_y > 280:
			return false
		if agent.cargo_kind == "care" and (data.version < 19 or agent.cargo > 0 or agent.forage_site < 0 or agent.forage_site == RAIN_SEED_SITE_ID or agent.expedition or agent.phase not in ["outbound", "collect", "return", "deliver"]):
			return false
		if agent.phase == "spoil":
			if data.version < 19 or agent.cargo_kind != "soil" or agent.cargo <= 0 or agent.expedition or agent.slot != -1 or agent.work_job != -1 or agent.timer > 1.0 or not _valid_path_points(agent.get("spoil_path")) or agent.spoil_path.is_empty() or agent.spoil_path.size() > 4096:
				return false
			if _pack_path(agent.spoil_path)[0] != MapLayout.HUB:
				return false
		elif agent.cargo_kind == "soil" or agent.has("spoil_path"):
			return false
		var queen_work: bool = agent.work_job >= QUEEN_CONNECTION_JOB_BASE
		if agent.work_job < -1 or agent.work_job >= (QUEEN_CONNECTION_JOB_BASE + MAX_ROOM_ID if queen_work else CONNECTION_JOB_BASE + MAX_ROOM_ID * MAX_ROOM_ID) or agent.work_job != floor(agent.work_job) or agent.work_delay < 0 or agent.work_delay > 1000 or agent.task_delay < 0 or agent.task_delay > 1000:
			return false
		if queen_work:
			if data.version < 15 or not data.connections is Array:
				return false
			var target := int(agent.work_job) - QUEEN_CONNECTION_JOB_BASE
			var valid_queen_job := false
			for edge in data.connections:
				if edge is Dictionary and edge.get("a") == -1 and edge.get("b") == target:
					valid_queen_job = true
			if not valid_queen_job:
				return false
		elif agent.work_job >= MAX_ROOM_ID:
			var encoded := int(agent.work_job) - CONNECTION_JOB_BASE
			var source := encoded / MAX_ROOM_ID
			var target := encoded % MAX_ROOM_ID
			var allow_rock := false
			if data.connections is Array:
				for edge in data.connections:
					if edge is Dictionary and edge.get("a") == source and edge.get("b") == target and edge.get("rock_cut",false) == true:
						allow_rock = true
			if encoded < 0 or source >= target or not _saved_can_connect(source,target,data.rooms,allow_rock):
				return false
		if agent.phase in ["processing", "cleaning", "tending_stock", "room_service", "mining_outbound", "mining_collect", "mining_return", "farming", "haul_outbound", "haul_wait", "haul_return"] and agent.slot < 0:
			if agent.phase not in ["mining_outbound", "mining_collect", "mining_return"] or agent.resource_id != ROOT_SEED_CACHE_ID:
				return false
		var source_count: int = DEFAULT_SURFACE_SITES.size() if data.version >= 22 else RAIN_SEED_SITE_ID
		if agent.forage_site < -1 or agent.forage_site >= source_count or agent.forage_site != floor(agent.forage_site) or agent.farming_input not in [0.0,2.0] or (agent.farming_input > 0 and agent.phase != "farming") or (data.version < 14 and agent.phase == "farming"):
			return false
		if agent.has("farming_food") and (agent.farming_input <= 0 or not _valid_plant_food(agent.farming_food, agent.farming_input)):
			return false
		if agent.processing_amount > 0 and agent.phase != "processing":
			return false
		if agent.slot >= 0:
			var valid_slot := false
			for room in data.rooms:
				if room.slot != agent.slot or room.progress < 1 or is_removing(room):
					continue
				if agent.phase == "farming":
					valid_slot = room.kind == "FUNGUS_FARM"
				elif agent.phase == "processing":
					valid_slot = room.kind == "PROCESSING_ROOM"
				elif agent.phase == "cleaning":
					valid_slot = room.kind == "REFUSE_ROOM"
				elif agent.phase == "nursing":
					valid_slot = is_brood_room(room.kind)
				elif agent.phase == "tending_stock":
					valid_slot = room.kind == "PANTRY_ROOM"
				elif agent.phase == "guarding":
					valid_slot = room.kind == "GUARD_ROOM"
				elif agent.phase == "room_service":
					valid_slot = true
				elif agent.phase in ["mining_outbound","mining_collect","mining_return"]:
					valid_slot = room.kind == ("PANTRY_ROOM" if agent.resource_id == ROOT_SEED_CACHE_ID else "MINE_ROOM")
				else:
					valid_slot = agent.phase in ["idle", "digging"] or room.kind == "PANTRY_ROOM" or (agent.cargo_kind == "protein" and room.kind == "PROCESSING_ROOM")
			if not valid_slot:
				return false
	var surface_limit := 384.0 + RAIN_SEED_AMOUNT if data.version >= 22 else (384.0 if data.version >= 14 else 60.0)
	if not data.surface_food is float or not is_finite(data.surface_food) or data.surface_food < 0 or data.surface_food > surface_limit or not data.delivered is float or not is_finite(data.delivered) or data.delivered < 0:
		return false
	for key in ["retired_excavation", "lost_workers", "attacked_cycle", "harmless_cycle"]:
		if not data[key] is float or not is_finite(data[key]):
			return false
	if data.retired_excavation < 0 or data.lost_workers < 0 or data.lost_workers != floor(data.lost_workers) or data.attacked_cycle < -1 or data.attacked_cycle != floor(data.attacked_cycle):
		return false
	if not data.spoil_pending is float or not is_finite(data.spoil_pending) or data.spoil_pending < 0:
		return false
	# A save cannot claim an attack or a harmless visit that has not started yet.
	var latest_cycle := int(floor((data.elapsed - DANGER_START) / DANGER_INTERVAL)) if data.elapsed >= DANGER_START else -1
	if data.attacked_cycle > latest_cycle or data.harmless_cycle > latest_cycle or data.harmless_cycle < -1 or data.harmless_cycle != floor(data.harmless_cycle):
		return false
	for key in ["saved_at", "hunger_time", "humidity", "starvation_clock", "contact_time", "enemy_health", "enemy_cycle", "defeated_predators", "expedition_size"]:
		if not data[key] is float or not is_finite(data[key]):
			return false
	if not data.saved_paused is bool or data.saved_at < 0 or data.hunger_time < 0 or data.humidity < 0 or data.humidity > 1 or data.starvation_clock < 0 or data.starvation_clock > STARVATION_INTERVAL or data.contact_time < 0 or data.contact_time > CONTACT_GRACE:
		return false
	if data.enemy_health < 0 or data.enemy_health > ENCOUNTERS.hunter.health or data.enemy_cycle < -1 or data.enemy_cycle != floor(data.enemy_cycle) or data.enemy_cycle > latest_cycle or data.defeated_predators < 0 or data.defeated_predators != floor(data.defeated_predators):
		return false
	if data.expedition_size < 0 or data.expedition_size > 6 or data.expedition_size != floor(data.expedition_size):
		return false
	var expedition_count := 0
	for agent in data.agents:
		if agent.expedition:
			expedition_count += 1
		if agent.phase == "combat" and not agent.expedition:
			return false
	if expedition_count != int(data.expedition_size):
		return false
	if not data.next_brood_id is float or not is_finite(data.next_brood_id) or data.next_brood_id < 1 or data.next_brood_id != floor(data.next_brood_id) or data.next_brood_id > 9007199254740991.0:
		return false
	var brood_ids: Array = []
	for item in data.brood:
		if not item.id is float or not is_finite(item.id) or item.id < 1 or item.id >= data.next_brood_id or item.id != floor(item.id) or item.id in brood_ids:
			return false
		brood_ids.append(item.id)
	for key in ["carcass_remaining", "carcass_x", "carcass_y", "carcass_cycle", "raw_protein", "protein_food", "waste"]:
		if not data[key] is float or not is_finite(data[key]):
			return false
	if data.carcass_remaining < 0 or data.carcass_remaining > 18 or data.raw_protein < 0 or data.raw_protein > 10000 or data.protein_food < 0 or data.protein_food > data.food or data.waste < 0 or data.waste > 10000 or data.carcass_cycle < -1 or data.carcass_cycle != floor(data.carcass_cycle) or data.carcass_cycle > latest_cycle:
		return false
	if not _valid_plant_food(data.plant_food, data.food - data.protein_food):
		return false
	if data.carcass_x < 0 or data.carcass_x > 520 or data.carcass_y < 0 or data.carcass_y > 280:
		return false
	if not data.pending_carcasses is Array or data.pending_carcasses.size() > 1000:
		return false
	var queued_cycles: Array = []
	for body in data.pending_carcasses:
		if not body is Dictionary or not body.has_all(["amount", "x", "y", "cycle"]):
			return false
		for key in ["amount", "x", "y", "cycle"]:
			if not body[key] is float or not is_finite(body[key]):
				return false
		if body.amount <= 0 or body.amount > 18 or body.x < 0 or body.x > 520 or body.y < 190 or body.y > 280 or body.cycle < 0 or body.cycle != floor(body.cycle) or body.cycle > data.carcass_cycle or body.cycle in queued_cycles:
			return false
		queued_cycles.append(body.cycle)
	# Every primary branch must terminate at the royal chamber through completed
	# ancestors. Optional links may form loops but can never create an island.
	for room in data.rooms:
		var cursor := int(room.slot)
		var ancestors: Array[int] = []
		while cursor >= 0:
			if cursor in ancestors:
				return false
			ancestors.append(cursor)
			var found := false
			for candidate in data.rooms:
				if int(candidate.slot) != cursor:
					continue
				if cursor != int(room.slot) and (candidate.progress < 1 or is_removing(candidate)):
					return false
				cursor = int(candidate.parent)
				found = true
				break
			if not found:
				return false
	if not data.connections is Array or data.connections.size() > MAX_ROOMS * (MAX_ROOMS - 1) / 2:
		return false
	var edges: Array[String] = []
	for connection in data.connections:
		if not connection is Dictionary or not connection.has_all(["a", "b", "progress"]):
			return false
		for key in ["a", "b", "progress"]:
			if not connection[key] is float or not is_finite(connection[key]):
				return false
		if not connection.get("rock_cut") is bool:
			return false
		if connection.a < -1 or connection.b >= MAX_ROOM_ID or connection.a >= connection.b or connection.a != floor(connection.a) or connection.b != floor(connection.b) or connection.progress < 0 or connection.progress > 1 or not _saved_can_connect(int(connection.a), int(connection.b),data.rooms,connection.rock_cut):
			return false
		if data.version < 15 and (connection.a == -1 or connection.rock_cut):
			return false
		if (data.version < 12 and connection.b >= 9) or (data.version < 13 and connection.b >= MapLayout.SLOT_COUNT):
			return false
		if (connection.a == -1 or connection.b >= MapLayout.SLOT_COUNT) and not _valid_geometry_path(connection.get("path"),MapLayout.position_for(int(connection.a),data.rooms),MapLayout.position_for(int(connection.b),data.rooms),data.rooms,[int(connection.a),int(connection.b)],connection.rock_cut):
			return false
		var edge := "%d:%d" % [int(connection.a), int(connection.b)]
		if edge in edges:
			return false
		edges.append(edge)
		var endpoints := 1 if connection.a == -1 else 0
		for room in data.rooms:
			if int(room.slot) in [int(connection.a), int(connection.b)]:
				if room.progress < 1 or is_removing(room):
					return false
				if (int(room.slot) == int(connection.a) and int(room.parent) == int(connection.b)) or (int(room.slot) == int(connection.b) and int(room.parent) == int(connection.a)):
					return false
				endpoints += 1
		if endpoints != 2 or (connection.has("removing") and not connection.removing is bool):
			return false
	var unsurfaced: float = data.spoil_pending
	var excavated: float = data.founding_progress * 0.3 + data.retired_excavation
	for agent in data.agents:
		if agent.phase == "spoil":
			unsurfaced += float(agent.cargo)
	for room in data.rooms:
		excavated += float(room.progress) * room_volume(room.kind)
	for connection in data.connections:
		excavated += float(connection.progress) * 0.25
	if unsurfaced > excavated + 0.000001:
		return false
	if not data.work_priorities is Dictionary or data.work_priorities.size() != WORK_ROLES.size():
		return false
	for role in WORK_ROLES:
		if not data.work_priorities.has(role) or not data.work_priorities[role] is float or not is_finite(data.work_priorities[role]) or data.work_priorities[role] < 0 or data.work_priorities[role] > 2 or data.work_priorities[role] != floor(data.work_priorities[role]):
			return false
	if not data.stock_tended_at is float or not is_finite(data.stock_tended_at) or data.stock_tended_at < -30 or data.stock_tended_at > data.elapsed:
		return false
	if not data.departure_clock is float or not is_finite(data.departure_clock) or data.departure_clock < 0 or data.departure_clock > DEPARTURE_INTERVAL:
		return false
	if not data.assignment_manual is bool:
		return false
	for key in ["clay_stock","lining_spent"]:
		if not data[key] is float or not is_finite(data[key]) or data[key] < 0 or data[key] > 10000:
			return false
	if not data.resource_patches is Array or data.resource_patches.size() > 65:
		return false
	var resource_ids: Array = []
	var saved_floors := _saved_floor_geometry(data.rooms,data.connections)
	var remaining_seeds := -1.0
	for patch in data.resource_patches:
		if not patch is Dictionary or not patch.has_all(["id","kind","x","y","remaining","discovered","access_slot","access_path"]):
			return false
		for key in ["id","x","y","remaining","access_slot"]:
			if not patch[key] is float or not is_finite(patch[key]):
				return false
		if patch.id < 0 or patch.id > ROOT_SEED_CACHE_ID or patch.id != floor(patch.id) or patch.id in resource_ids or patch.remaining < 0 or patch.remaining > 10000 or not patch.discovered is bool or patch.x < MapLayout.WORLD_LEFT or patch.x > MapLayout.WORLD_RIGHT or patch.y < 280 or patch.y > MapLayout.WORLD_BOTTOM or patch.access_slot < -1 or patch.access_slot >= MAX_ROOM_ID or patch.access_slot != floor(patch.access_slot):
			return false
		if patch.id == ROOT_SEED_CACHE_ID:
			if patch.kind != "seed" or Vector2(patch.x, patch.y) != ROOT_HOLLOW_CENTER or patch.remaining > ROOT_SEED_AMOUNT:
				return false
			remaining_seeds = patch.remaining
		elif patch.kind not in ["clay", "protein"]:
			return false
		resource_ids.append(patch.id)
		if not _valid_path_points(patch.access_path):
			return false
		if patch.discovered and not _resource_access_valid(patch,data.rooms,saved_floors):
			return false
		if not patch.discovered and (not patch.access_path.is_empty() or patch.access_slot != -1):
			return false
	if remaining_seeds < 0.0:
		return false
	for agent in data.agents:
		if agent.assigned_room >= 0:
			var found := false
			for room in data.rooms:
				if room.slot == agent.assigned_room and room.progress >= 1 and not is_removing(room):
					found = true
			if not found:
				return false
		if agent.phase in ["mining_outbound","mining_collect","mining_return"]:
			var found := false
			var kind: String = agent.cargo_kind
			if agent.resource_id == ROOT_SEED_CACHE_ID:
				if kind != "plant" or agent.forage_site != -1 or agent.expedition or (agent.phase != "mining_return" and agent.cargo > 0) or data.version < 20:
					return false
				remaining_seeds += agent.cargo
				kind = "seed"
			for patch in data.resource_patches:
				if patch.id == agent.resource_id and patch.discovered and patch.kind == kind:
					found = true
			if not found:
				return false
		elif agent.resource_id != -1 or (agent.cargo_kind == "clay" and agent.cargo > 0):
			return false
	if remaining_seeds > ROOT_SEED_AMOUNT + 0.000001:
		return false
	if not _valid_haul_data(data,saved_floors):
		return false
	assignment_manual = data.assignment_manual
	clay_stock = data.clay_stock
	lining_spent = data.lining_spent
	resource_patches = data.resource_patches
	_resource_scan_revision = -1
	for patch in resource_patches:
		patch.id = int(patch.id)
		patch.access_slot = int(patch.access_slot)
	selected_brood_caste = data.selected_brood_caste
	departure_clock = data.departure_clock
	work_priorities = data.work_priorities
	for role in WORK_ROLES:
		work_priorities[role] = int(work_priorities[role])
	stock_tended_at = data.stock_tended_at
	connections = data.connections
	for connection in connections:
		connection.a = int(connection.a)
		connection.b = int(connection.b)
	next_brood_id = int(data.next_brood_id)
	carcass_remaining = data.carcass_remaining
	carcass_position = Vector2(data.carcass_x, data.carcass_y)
	carcass_cycle = int(data.carcass_cycle)
	carcass_haul = data.carcass_haul
	if not carcass_haul.is_empty():
		carcass_haul.slot = int(carcass_haul.slot)
		carcass_haul.serial = int(carcass_haul.serial)
		# Geometry is a packed 32-bit Vector2 route. Normalize JSON's parsed
		# 64-bit decimals back to that geometry so checkpoints remain exact.
		var haul_route := _pack_path(carcass_haul.path)
		var legacy_start := _haul_surface_start(haul_route, NestArt.legacy_surface_tunnel())
		if legacy_start >= 1:
			var endpoint := haul_route[-1]
			haul_route.resize(legacy_start)
			haul_route.append_array(NestArt.surface_tunnel())
			haul_route.append(endpoint)
		carcass_haul.path = _save_path(haul_route)
		for index in carcass_haul.ids.size():
			carcass_haul.ids[index] = int(carcass_haul.ids[index])
	carcasses_delivered = int(data.carcasses_delivered)
	bounty_claimed = data.bounty_claimed
	pending_carcasses = data.pending_carcasses
	for body in pending_carcasses:
		body.cycle = int(body.cycle)
	raw_protein = data.raw_protein
	protein_food = data.protein_food
	plant_food = data.plant_food
	waste = data.waste
	saved_at = data.saved_at
	saved_paused = data.saved_paused
	hunger_time = data.hunger_time
	humidity = data.humidity
	starvation_clock = data.starvation_clock
	contact_time = data.contact_time
	enemy_health = data.enemy_health
	encounter_seed = int(data.encounter_seed)
	encounter_from = int(data.encounter_from)
	enemy_cycle = int(data.enemy_cycle)
	defeated_predators = int(data.defeated_predators)
	expedition_size = int(data.expedition_size)
	away_mode = false
	retired_excavation = data.retired_excavation
	spoil_pending = data.spoil_pending
	lost_workers = int(data.lost_workers)
	attacked_cycle = int(data.attacked_cycle)
	harmless_cycle = int(data.harmless_cycle)
	agents = data.agents
	next_agent_id = int(data.next_agent_id)
	for agent in agents:
		agent.id = int(agent.id)
		agent.slot = int(agent.slot)
		agent.work_job = int(agent.work_job)
		agent.assigned_room = int(agent.assigned_room)
		agent.resource_id = int(agent.resource_id)
		agent.forage_site = int(agent.forage_site)
		if agent.phase == "spoil":
			agent["spoil_path"] = _save_path(_pack_path(agent.spoil_path))
	quest_progress = data.quest_progress
	for index in quest_progress.size():
		quest_progress[index] = int(quest_progress[index])
	quest_claimed = int(data.quest_claimed)
	fungus_harvested = int(data.fungus_harvested)
	fungus = int(data.fungus)
	surface_sites = data.surface_sites
	for site in surface_sites:
		site.id = int(site.id)
		site.priority = int(site.priority)
	delivered = data.delivered
	rooms = data.rooms
	for room in rooms:
		room.slot = int(room.slot)
		room.parent = int(room.parent)
	elapsed = data.elapsed
	food = data.food # Capacity reduction keeps existing food as temporary overflow.
	workers = int(data.workers)
	brood = data.brood
	for item in brood:
		item.stage = int(item.stage)
		item.id = int(item.id)
	chamber_ready = data.chamber_ready
	founding_progress = clampf(data.founding_progress, 0, 1)
	founding_elapsed = data.founding_elapsed
	lay_clock = data.lay_clock
	gather_priority = data.gather_priority
	accumulator = 0.0
	refresh_topology()
	_observe_quests()
	return true
