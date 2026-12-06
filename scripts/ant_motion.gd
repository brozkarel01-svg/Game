class_name AntMotion
extends RefCounted

# Presentation state belongs to stable worker IDs, never to array positions.
# Branches meet at the royal chamber hub, so changing jobs walks through the
# existing entrance instead of drawing a straight shortcut through solid soil.
const HUB := Vector2(280, 432)
const SPEED := 70.0
# Reserve a little arc-length budget for the outer side of bends. Visible lane
# following can catch its centre-line coordinate without lagging or snapping.
const CRUISE_SPEED := 62.0
const IDLE_SPEED := 12.0
const TURN_SPEED := 8.0
const ACCELERATION := 210.0
const BRAKING := 260.0
const STATION_RADIUS := 0.8
const LANE_WIDTH := 1.7
var poses: Dictionary = {}
var _paths: Dictionary = {}
var _lengths: Dictionary = {}
var _distances: Dictionary = {}
var _initialized := false
var _colony: Colony
var _topology_revision := -1
const RETAINED_BRANCH_BASE := 1000000
const MINING_BRANCH_BASE := 200000
const HAUL_BRANCH := 400000
var _haul_serial := -1
var _next_retained_branch := RETAINED_BRANCH_BASE
var _mining_revisions: Dictionary = {}
var _mining_entries: Dictionary = {}
var _junctions: Dictionary = {}
var _protein_branch := -3
var _protein_endpoint := Vector2.INF
var _protein_routes: Dictionary = {}
var _spoil_branches: Dictionary = {}
var _next_protein_branch := -3
var _work_view: Dictionary = {}

func clear() -> void:
	poses.clear()
	_paths.clear()
	_lengths.clear()
	_distances.clear()
	_junctions.clear()
	_protein_routes.clear()
	_spoil_branches.clear()
	_protein_endpoint = Vector2.INF
	_protein_branch = -3
	_next_protein_branch = -3
	_next_retained_branch = RETAINED_BRANCH_BASE
	_mining_revisions.clear()
	_mining_entries.clear()
	_haul_serial = -1
	_colony = null
	_topology_revision = -1
	_initialized = false
	_work_view = {}

func path(branch: int) -> PackedVector2Array:
	if not _paths.has(branch):
		var points := PackedVector2Array([HUB])
		if branch == -2:
			points.append_array(NestArt.surface_tunnel())
			points.append(Colony.SURFACE_FOOD)
		elif branch == -1:
			points.append(Vector2(152, 448))
		elif branch <= -3:
			points.append_array(NestArt.surface_tunnel())
			points.append(Colony.SURFACE_FOOD)
		elif _colony != null and branch >= 1000 and branch < MINING_BRANCH_BASE:
			points = _colony.work_path().duplicate()
		elif _colony != null:
			points = _colony.room_access_path(branch).duplicate()
		else:
			points = MapLayout.path_to_slot(branch).duplicate()
		_paths[branch] = points
	return _paths[branch]

func _cache_path(branch: int, points: PackedVector2Array) -> void:
	if points.size() < 2:
		points = PackedVector2Array([HUB, HUB])
	if _paths.has(branch) and _paths[branch] == points:
		return
	if _paths.has(branch):
		# A new shortcut can change a room's best route while a visible ant is
		# still on its previous route. Preserve that route until it walks out.
		var retained := -1
		var old_length := length(branch)
		var new_length := _segment_length(points)
		for pose in poses.values():
			if int(pose.branch) != branch:
				continue
			var old_base := point(branch, pose.distance)
			var same_prefix := NestArt.point_along(points, pose.distance / maxf(new_length, 0.001))
			if pose.distance <= new_length and old_base.distance_to(same_prefix) <= 0.01:
				continue
			# A parked worker stays in the same room when that room gains a
			# shorter route. Only its distance coordinate needs rebasing.
			if absf(pose.distance - old_length) <= 0.01 and old_base.distance_to(points[-1]) <= 0.01:
				pose.distance = new_length
				continue
			if retained < 0:
				retained = _next_retained_branch
				_next_retained_branch += 1
				_paths[retained] = _paths[branch]
			pose.branch = retained
	_paths[branch] = points
	_lengths.erase(branch)
	_distances.erase(branch)
	_junctions.clear()

func _sync_topology(colony: Colony) -> void:
	if _colony != colony:
		clear()
		_colony = colony
	if _topology_revision != colony.topology_revision:
		var slots: Array[int] = []
		for slot in MapLayout.SLOT_COUNT:
			slots.append(slot)
		for room in colony.rooms:
			if int(room.slot) not in slots:
				slots.append(int(room.slot))
		for slot in slots:
			_cache_path(slot, colony.room_access_path(slot).duplicate())
		_topology_revision = colony.topology_revision
	var job := colony.active_job()
	if not job.is_empty():
		_cache_path(colony.work_key(), colony.work_path().duplicate())
	var occupied: Dictionary = {}
	for pose in poses.values():
		occupied[int(pose.branch)] = true
	for branch in _paths.keys():
		if int(branch) >= RETAINED_BRANCH_BASE and not occupied.has(branch):
			_paths.erase(branch)
			_lengths.erase(branch)
			_distances.erase(branch)

func _junction(from: int, to: int) -> Vector2:
	var key := Vector2i(from, to)
	if _junctions.has(key):
		return _junctions[key]
	var a := path(from)
	var b := path(to)
	var a_distance := 0.0
	var b_distance := 0.0
	for i in range(1, mini(a.size(), b.size())):
		if not a[i].is_equal_approx(b[i]):
			break
		a_distance += a[i - 1].distance_to(a[i])
		b_distance += b[i - 1].distance_to(b[i])
	var junction := Vector2(a_distance, b_distance)
	_junctions[key] = junction
	return junction

func length(branch: int) -> float:
	if not _lengths.has(branch):
		var points := path(branch)
		var cumulative := PackedFloat64Array([0.0])
		var total := 0.0
		for i in range(1, points.size()):
			total += points[i - 1].distance_to(points[i])
			cumulative.append(total)
		_lengths[branch] = total
		_distances[branch] = cumulative
	return _lengths[branch]

func point(branch: int, distance: float) -> Vector2:
	# Shared route geometry is fixed. Cached arc lengths avoid scanning and
	# remeasuring every curve several times per worker on a phone.
	var total := length(branch)
	var points := path(branch)
	var cumulative: PackedFloat64Array = _distances[branch]
	var value := clampf(distance, 0, total)
	var low := 0
	var high := points.size() - 1
	while high - low > 1:
		var middle := (low + high) / 2
		if cumulative[middle] <= value:
			low = middle
		else:
			high = middle
	var span := cumulative[high] - cumulative[low]
	return points[low].lerp(points[high], (value - cumulative[low]) / maxf(span, 0.001))

func _protein_route(endpoint: Vector2) -> int:
	if endpoint.is_zero_approx():
		endpoint = Colony.SURFACE_FOOD
	if _protein_routes.has(endpoint) and _paths.has(_protein_routes[endpoint]):
		return int(_protein_routes[endpoint])
	var branch := _next_protein_branch
	_next_protein_branch -= 1
	var route := PackedVector2Array([HUB])
	route.append_array(NestArt.surface_tunnel())
	route.append(endpoint)
	_paths[branch] = route
	_protein_routes[endpoint] = branch
	return branch

func _sync_protein_path(colony: Colony) -> void:
	var endpoint: Vector2 = colony.carcass_position
	if endpoint.is_zero_approx():
		endpoint = Colony.SURFACE_FOOD
	if _protein_endpoint.is_equal_approx(endpoint):
		return
	_protein_endpoint = endpoint
	_protein_branch = _protein_route(endpoint)
	# Keep older source routes until their visible carriers have left them.
	var retained: Dictionary = {_protein_branch: true}
	for pose in poses.values():
		retained[int(pose.branch)] = true
	for key in _paths.keys():
		if int(key) <= -3 and not retained.has(key):
			_paths.erase(key)
			_lengths.erase(key)
			_distances.erase(key)
	for source in _protein_routes.keys():
		if not _paths.has(_protein_routes[source]):
			_protein_routes.erase(source)

func _mining_branch(colony: Colony, agent: Dictionary) -> Dictionary:
	# Each deposit keeps its own route. The trip can turn back through an
	# ancestor chamber; it never creates a straight walk through intact soil.
	var slot := int(agent.slot)
	var resource_id := int(agent.get("resource_id", -1))
	var branch := MINING_BRANCH_BASE + maxi(0, resource_id) * (Colony.MAX_ROOM_ID + 1) + slot + 1
	if not _paths.has(branch) or int(_mining_revisions.get(branch, -1)) != _topology_revision:
		var entry := colony.mining_origin_path(agent)
		var route := entry.duplicate()
		var trip := colony.mining_route(agent)
		for position_ in trip:
			if route.is_empty() or not route[-1].is_equal_approx(position_):
				route.append(position_)
		_cache_path(branch, route)
		_mining_revisions[branch] = _topology_revision
		_mining_entries[branch] = _segment_length(entry)
	return {"branch": branch, "entry": float(_mining_entries[branch])}

func _haul_processor_branch(colony: Colony) -> int:
	if not colony.carcass_haul.is_empty() and int(colony.carcass_haul.serial) != _haul_serial:
		var prefix := PackedVector2Array()
		for position_ in colony.haul_path():
			prefix.append(position_)
			if position_.distance_to(HUB) < 0.01:
				break
		prefix.reverse()
		_cache_path(HAUL_BRANCH,prefix)
		_haul_serial = int(colony.carcass_haul.serial)
	return HAUL_BRANCH

func _goal(colony: Colony, agent: Dictionary, time: float) -> Dictionary:
	var branch := int(agent.slot)
	var distance := length(branch)
	var local: Variant = null
	var dirt := false
	var working := false
	var fighting := false
	var processing := false
	var cleaning := false
	var nursing := false
	var guarding := false
	var tending_stock := false
	var mining := false
	var farming := false
	var hauling := false
	var look_at: Variant = null
	var kind: String = agent.get("cargo_kind", "plant")
	if agent.phase == "spoil":
		var id := int(agent.id)
		if not _paths.has(_spoil_branches.get(id, -1)) or not _spoil_branches.has(id):
			_spoil_branches[id] = _next_retained_branch
			_next_retained_branch += 1
			_cache_path(_spoil_branches[id], Colony._pack_path(agent.spoil_path))
		branch = int(_spoil_branches[id])
		distance = length(branch)
		var surface_branch := _protein_route(Colony.SPOIL_PILE)
		var walked := float(agent.travel) * (distance + length(surface_branch))
		if walked <= distance:
			distance -= walked
		else:
			branch = surface_branch
			distance = walked - distance
	elif agent.phase in ["haul_outbound","haul_wait","haul_return"] and not colony.carcass_haul.is_empty():
		branch = _haul_processor_branch(colony)
		distance = length(branch)
		var surface_branch := _protein_route(Vector2(agent.carcass_x,agent.carcass_y))
		var fraction := float(agent.travel)
		if agent.phase in ["haul_wait","haul_return"]:
			fraction = colony.haul_participant_progress(int(agent.id),float(_work_view.get("haul_progress",colony.carcass_haul.progress)))
			hauling = true
			working = true
			look_at = colony.haul_position(float(_work_view.get("haul_progress",colony.carcass_haul.progress)))
		elif float(agent.task_delay) > 0:
			fraction = 0.0
		var travel := fraction*(distance+length(surface_branch))
		if travel <= distance:
			distance -= travel
		else:
			branch = surface_branch
			distance = travel-distance
	elif agent.phase in ["mining_outbound", "mining_collect", "mining_return"]:
		var route := _mining_branch(colony, agent)
		branch = int(route.branch)
		var entry := float(route.entry)
		distance = entry + (length(branch) - entry) * clampf(float(agent.travel), 0, 1)
		if agent.phase == "mining_collect":
			local = path(branch)[-1]
			look_at = local + Vector2(4, -2)
			mining = true
			working = true
			dirt = fposmod(time * 0.8 + int(agent.id) * 0.19, 1.0) > 0.5
	elif agent.phase == "combat":
		branch = -2
		distance = length(-2)
		local = colony.combat_position(agent)
		fighting = colony.danger_active() and colony.enemy_health > 0 and Vector2(local).distance_to(colony.spider_position()) <= 52
		if fighting:
			look_at = colony.spider_position()
	elif agent.phase in ["outbound", "collect", "return", "deliver", "carcass_outbound", "carcass_collect"]:
		var surface_branch := -2
		if kind == "plant" and not agent.get("expedition",false):
			var endpoint := colony.surface_site_position(int(agent.get("forage_site",-1)))
			if not endpoint.is_equal_approx(Colony.SURFACE_FOOD):
				surface_branch = _protein_route(endpoint)
		if kind == "protein" or agent.phase in ["carcass_outbound", "carcass_collect"]:
			var endpoint := Vector2(float(agent.get("carcass_x", colony.carcass_position.x)), float(agent.get("carcass_y", colony.carcass_position.y)))
			surface_branch = _protein_route(endpoint)
		var travel: float = agent.travel * (distance + length(surface_branch))
		if travel <= distance:
			distance -= travel
		else:
			branch = surface_branch
			distance = travel - distance
		if agent.phase in ["collect", "carcass_collect"]:
			var berth := int(agent.id) % 18
			local = path(surface_branch)[-1] + Vector2((berth % 6 - 2.5) * 4.0, (berth / 6 - 1) * 4.0)
			look_at = path(surface_branch)[-1]
	elif agent.phase == "guarding":
		if int(agent.slot) >= 0:
			branch = int(agent.slot)
			distance = length(branch)
			local = colony.guard_position(agent, time)
			look_at = colony.room_center(branch) + Vector2(0, -15)
		else:
			branch = -2
			var watch := colony.guard_position(agent, time)
			distance = _closest_distance(branch, watch)
			look_at = NestArt.point_along(NestArt.surface_tunnel(), 0.15)
		guarding = float(agent.get("task_delay", 0.0)) <= 0.0
	elif agent.phase in ["nursing", "tending_stock", "room_service"]:
		branch = int(agent.slot)
		distance = length(branch)
		var ready := float(agent.get("task_delay", 0.0)) <= 0.0
		if agent.phase == "nursing":
			local = colony.nursing_position(agent)
			nursing = ready
			var beds := PackedVector2Array([Vector2(-29, -5), Vector2(0, 8), Vector2(29, -5)])
			look_at = colony.room_center(branch) + beds[posmod(int(agent.id) - 1, 3)] if branch >= 0 else Vector2(277, 434)
		else:
			var stock := colony.storage_position(branch)
			local = stock + Vector2(-12 + int(agent.id) % 3 * 10, 10)
			tending_stock = ready
			look_at = stock
		working = ready
	elif agent.phase in ["processing", "cleaning", "farming"]:
		# The simulation chooses the nearest suitable work site. Do not send a
		# visible worker to a different, first-listed chamber of the same kind.
		branch = int(agent.slot)
		distance = length(branch)
		var berth := int(agent.id) % 4
		local = colony.storage_position(branch) + Vector2((berth % 2 - 0.5) * 14, (berth / 2 - 0.5) * 7)
		working = float(agent.get("task_delay", 0.0)) <= 0.0
		processing = agent.phase == "processing" and working
		cleaning = agent.phase == "cleaning" and working
		farming = agent.phase == "farming" and working
	elif agent.phase == "idle":
		branch = _rest_branch(colony, agent)
		distance = length(branch)
		local = _rest_position(colony, branch, int(agent.id))
		if branch == -1:
			# A resting worker near the queen exits at the nearest point of the
			# open royal passage, not via a needless trip to the food pile first.
			distance = _closest_distance(branch, local)
		# Keep the route anchor fixed while strolling between quiet pockets.
		# Stable IDs stagger the pauses; simulation time also respects pause/speed.
		var center := Vector2(244, 422) if branch < 0 else colony.storage_position(branch)
		var inward: Vector2 = (center - Vector2(local)).normalized()
		var stop := posmod(int(floor(time / (3.0 + int(agent.id) % 3) + int(agent.id) * 0.73)), 3)
		if stop > 0:
			local += inward * (9.0 if stop == 1 else 5.0) + inward.orthogonal() * (4.0 if stop == 1 else -4.0)
	elif agent.phase == "digging" and not colony.active_job().is_empty():
		var job := colony.active_job()
		branch = colony.work_key()
		var entry_length := colony.work_entry_distance()
		var full_length := length(branch)
		var progress := float(job.progress)
		var front := colony.work_front()
		if int(_work_view.get("key", -999)) == colony.work_key():
			progress = float(_work_view.get("progress", progress))
			front = _work_view.get("front", front)
		var connection: bool = job.type == "connection"
		if connection or progress < 0.45:
			var fraction := progress if connection else progress / 0.45
			distance = entry_length + (full_length - entry_length) * clampf(fraction, 0, 1)
			distance = maxf(entry_length, distance - 10.0)
		else:
			distance = full_length
			var center := colony.room_center(int(job.slot))
			var cycle := fposmod(time * 0.65 + int(agent.id) * 0.19, 1.0)
			local = front.move_toward(center, 8 + (1 - cos(cycle * TAU)) * 2)
			dirt = cycle > 0.5
		working = float(agent.get("work_delay", 0.0)) <= 0.0
		look_at = front
	return {"branch": branch, "distance": distance, "local": local, "dirt": dirt, "working": working, "fighting": fighting, "processing": processing, "cleaning": cleaning, "nursing": nursing, "guarding": guarding, "tending_stock": tending_stock, "mining": mining, "farming": farming,"hauling":hauling, "look_at": look_at, "cargo_kind": kind, "work_key": colony.work_key() if agent.phase == "digging" else -1}

# Resting ants use quiet chamber pockets, not a repeated eight-ant grid at
# the queen's food pile. The same ID keeps its own berth throughout a pause.
func _rest_branch(colony: Colony, agent: Dictionary) -> int:
	return colony.resting_slot(agent)

func _rest_position(colony: Colony, branch: int, id: int) -> Vector2:
	if branch < 0:
		# Leave the queen, brood beds and seed stock a clear walking lane.
		var royal := PackedVector2Array([Vector2(176, 402), Vector2(198, 390), Vector2(222, 389), Vector2(247, 390), Vector2(270, 392), Vector2(294, 402), Vector2(316, 414), Vector2(318, 436), Vector2(300, 449), Vector2(247, 454), Vector2(225, 456), Vector2(201, 450), Vector2(181, 424)])
		return royal[posmod(id * 5, royal.size())] + Vector2(sin(id * 2.1), cos(id * 1.3)) * 1.2
	var pockets := PackedVector2Array([Vector2(-39, -9), Vector2(-20, 11), Vector2(-3, -12), Vector2(15, 13), Vector2(38, -10), Vector2(-40, 13), Vector2(-20, -13), Vector2(0, 12), Vector2(20, -10), Vector2(40, 10), Vector2(-31, 1), Vector2(-10, 1), Vector2(10, 1), Vector2(31, 0)])
	# Leave room for the body to turn even in the narrower ventilation chamber.
	return colony.storage_position(branch) + pockets[posmod(id * 5, pockets.size())] * 0.74 + Vector2(sin(id * 1.9), cos(id * 2.3)) * 1.2

func _closest_distance(branch: int, position: Vector2) -> float:
	var points := path(branch)
	var along := 0.0
	var best := INF
	var result := 0.0
	for i in range(1, points.size()):
		var segment := points[i] - points[i - 1]
		var size := segment.length()
		if size <= 0:
			continue
		var fraction := clampf((position - points[i - 1]).dot(segment) / segment.length_squared(), 0, 1)
		var distance := position.distance_squared_to(points[i - 1] + segment * fraction)
		if distance < best:
			best = distance
			result = along + fraction * size
		along += size
	return result

func _segment_length(points: PackedVector2Array) -> float:
	var result := 0.0
	for index in range(1, points.size()):
		result += points[index - 1].distance_to(points[index])
	return result

func _move(pose: Dictionary, destination: Vector2, budget: float) -> float:
	var before: Vector2 = pose.position
	pose.position = before.move_toward(destination, budget)
	return maxf(0.0, budget - before.distance_to(pose.position))

func _leaves_local(pose: Dictionary, goal: Dictionary) -> bool:
	return pose.local and (pose.branch != goal.branch or goal.local == null or absf(goal.distance - pose.distance) > 0.001)

func _remaining(pose: Dictionary, goal: Dictionary) -> float:
	var distance := 0.0
	var branch := int(pose.branch)
	var leaving := _leaves_local(pose, goal)
	if leaving:
		distance += pose.position.distance_to(point(branch, pose.distance))
	if branch != goal.branch:
		var junction := _junction(branch, int(goal.branch))
		distance += maxf(0, pose.distance - junction.x) + absf(goal.distance - junction.y)
	else:
		distance += absf(goal.distance - pose.distance)
	if goal.local != null:
		distance += point(int(goal.branch), goal.distance).distance_to(goal.local) if not pose.local or leaving else pose.position.distance_to(goal.local)
	return distance

func _settled(pose: Dictionary, goal: Dictionary) -> bool:
	if int(pose.branch) != int(goal.branch) or absf(goal.distance - pose.distance) > STATION_RADIUS:
		return false
	return goal.local != null and pose.position.distance_to(goal.local) <= STATION_RADIUS

func _towards(pose: Dictionary, goal: Dictionary) -> Vector2:
	var branch := int(pose.branch)
	if _leaves_local(pose, goal):
		return point(branch, pose.distance) - Vector2(pose.position)
	if branch != goal.branch:
		var junction := _junction(branch, int(goal.branch))
		if pose.distance <= junction.x + 0.001:
			return point(int(goal.branch), move_toward(pose.distance, goal.distance, 8)) - Vector2(pose.position)
		return point(branch, maxf(junction.x, pose.distance - 8)) - Vector2(pose.position)
	if absf(goal.distance - pose.distance) > 0.001:
		# Entrance guards pause at the end of their short patrol instead of
		# spinning at every subpixel reversal of its slowly moving target.
		if goal.guarding and absf(goal.distance - pose.distance) <= STATION_RADIUS:
			return Vector2.ZERO
		var ahead := move_toward(pose.distance, goal.distance, 8)
		return point(branch, ahead) - Vector2(pose.position)
	if goal.local != null and not _settled(pose, goal):
		return Vector2(goal.local) - Vector2(pose.position)
	return Vector2.ZERO

func _lane_target(pose: Dictionary, sign_: float) -> Vector2:
	var branch := int(pose.branch)
	var total := length(branch)
	var distance: float = pose.distance
	var taper := clampf(minf(distance, total - distance) / 15.0, 0, 1)
	var tangent := point(branch, distance + 4) - point(branch, distance - 4)
	if tangent.is_zero_approx():
		return pose.position
	return Vector2(pose.position) + tangent.normalized().orthogonal() * sign_ * LANE_WIDTH * taper

func _render_motion(pose: Dictionary, agent: Dictionary, delta: float, previous_distance: float, previous_branch: int) -> float:
	var sign_: float = pose.get("travel_sign", 1.0)
	if previous_branch == int(pose.branch) and absf(float(pose.distance) - previous_distance) > 0.001:
		sign_ = signf(float(pose.distance) - previous_distance)
		pose.travel_sign = sign_
	var target: Vector2 = pose.position
	# Two narrow lanes are presentation only. Logical navigation remains on
	# the shared excavated centre line, and stations taper smoothly to zero.
	if not pose.local and agent.phase in ["outbound", "return", "carcass_outbound", "collect", "carcass_collect", "deliver", "mining_outbound", "mining_collect", "mining_return", "spoil"]:
		target = _lane_target(pose, sign_)
	var before: Vector2 = pose.render_position
	pose.render_position = before.move_toward(target, SPEED * delta)
	return before.distance_to(pose.render_position)

func _initial_angle(agent: Dictionary, branch: int, distance: float) -> float:
	if agent.phase == "spoil":
		var forward := point(branch, distance + 2.0) - point(branch, distance - 2.0)
		return (forward if branch <= -2 else -forward).angle()
	if agent.phase not in ["outbound", "collect", "return", "deliver", "digging", "combat", "carcass_outbound", "carcass_collect", "processing", "cleaning", "nursing", "guarding", "tending_stock", "room_service", "mining_outbound", "mining_collect", "mining_return", "farming", "haul_outbound","haul_wait","haul_return"]:
		return 0.0
	if agent.phase == "combat":
		return 0.0
	var sign_ := 1.0
	if branch <= -2:
		sign_ = 1.0 if agent.phase in ["outbound", "collect", "carcass_outbound", "carcass_collect", "haul_outbound"] else -1.0
	elif agent.phase in ["outbound", "collect", "carcass_outbound", "carcass_collect", "haul_outbound"]:
		sign_ = -1.0
	elif agent.phase == "mining_return":
		sign_ = -1.0
	var before := point(branch, distance - sign_ * 2)
	var after := point(branch, distance + sign_ * 2)
	return (after - before).angle()

func update(colony: Colony, agents: Array, time: float, delta: float, work_view: Dictionary = {}) -> void:
	_sync_topology(colony)
	_work_view = work_view
	_sync_protein_path(colony)
	var live: Dictionary = {}
	for agent in agents:
		live[int(agent.id)] = true
	for id in poses.keys():
		if not live.has(id):
			poses.erase(id)
			_spoil_branches.erase(id)
	for agent in agents:
		var id := int(agent.id)
		if agent.phase != "spoil":
			_spoil_branches.erase(id)
		var goal := _goal(colony, agent, time)
		if not poses.has(id):
			# Existing trips restore their route coordinate. Newly emerged workers
			# start at the pupal bed and walk into the colony's assigned job.
			var birth_slot := colony.nursery_slot()
			var branch: int = birth_slot if _initialized else goal.branch
			var distance: float = length(branch) if _initialized else goal.distance
			var position := point(branch, distance)
			var parked: bool = _initialized or (agent.phase in ["idle", "combat"] and goal.local != null)
			if _initialized:
				position = colony.room_center(birth_slot) + Vector2(25, -5) if birth_slot >= 0 else Vector2(277, 434)
				if birth_slot < 0:
					distance = _closest_distance(branch, position)
			elif parked:
				position = goal.local
			poses[id] = {"position": position, "render_position": position, "speed": 0.0, "travel_sign": 1.0, "turning": false, "angle": _initial_angle(agent, branch, distance), "branch": branch, "distance": distance, "local": parked, "walking": false, "working": false, "work_key": -1, "fighting": false, "processing": false, "cleaning": false, "nursing": false, "guarding": false, "tending_stock": false, "role": colony.work_role(agent), "cargo_kind": agent.get("cargo_kind", "plant"), "attack_phase": 0.0, "cargo": agent.cargo > 0, "dirt": false, "gait": 0.0}
			if agent.cargo > 0 and poses[id].cargo_kind == "plant":
				poses[id]["cargo_style"] = colony.carried_plant_kind(agent)
		var pose: Dictionary = poses[id]
		if not pose.has("hauling"):
			pose.hauling = false
		if delta <= 0:
			continue
		var original: Vector2 = pose.position
		var previous_distance: float = pose.distance
		var previous_branch := int(pose.branch)
		var previous_angle: float = pose.angle
		var desired := _towards(pose, goal)
		var heading := desired
		if desired.length_squared() <= 0.0025 and goal.look_at != null:
			heading = Vector2(goal.look_at) - Vector2(pose.position)
		var error := 0.0
		if heading.length_squared() > 0.0025:
			pose.angle = rotate_toward(pose.angle, heading.angle(), TURN_SPEED * delta)
		if desired.length_squared() > 0.0025:
			error = absf(angle_difference(pose.angle, desired.angle()))
		var remaining := _remaining(pose, goal)
		var speed_limit := IDLE_SPEED if agent.phase == "idle" and pose.local and not _leaves_local(pose, goal) else CRUISE_SPEED
		var speed_target := minf(speed_limit, sqrt(maxf(0, 2.0 * BRAKING * remaining)))
		if desired.length_squared() <= 0.00000001 or error > 0.8:
			speed_target = 0.0
		else:
			speed_target *= cos(error) * cos(error)
		var old_speed: float = pose.speed
		var rate := BRAKING if speed_target < old_speed else ACCELERATION
		pose.speed = move_toward(old_speed, speed_target, rate * delta)
		# Integrate the accelerating interval and remaining cruise separately.
		# This remains correct when a slow frame reaches its target mid-frame.
		var ramp_time := minf(maxf(0, delta), absf(speed_target - old_speed) / rate)
		var budget := (old_speed + float(pose.speed)) * 0.5 * ramp_time + float(pose.speed) * maxf(0, delta - ramp_time)
		if error > 0.8 or desired.length_squared() <= 0.00000001:
			budget = 0.0
		var base := point(int(pose.branch), pose.distance)
		# Leave an excavation alcove through its centre before changing branches.
		if _leaves_local(pose, goal):
			budget = _move(pose, base, budget)
			if pose.position.distance_to(base) < 0.001:
				pose.local = false
		if not pose.local:
			if pose.branch != goal.branch:
				var junction := _junction(int(pose.branch), int(goal.branch))
				if pose.distance < junction.x:
					junction = Vector2(pose.distance, pose.distance)
				var distance_to_junction: float = maxf(0.0, pose.distance - junction.x)
				var walked := minf(budget, distance_to_junction)
				pose.distance = maxf(junction.x, pose.distance - walked)
				budget -= walked
				pose.position = point(int(pose.branch), pose.distance)
				if pose.distance <= junction.x + 0.001:
					pose.branch = goal.branch
					pose.distance = junction.y
			if pose.branch == goal.branch:
				if goal.guarding and absf(goal.distance - pose.distance) <= STATION_RADIUS:
					budget = 0.0
				var walked := minf(budget, absf(goal.distance - pose.distance))
				pose.distance = move_toward(pose.distance, goal.distance, walked)
				budget -= walked
				pose.position = point(int(pose.branch), pose.distance)
		if pose.branch == goal.branch and absf(pose.distance - goal.distance) < 0.001 and goal.local != null:
			if not _settled(pose, goal):
				budget = _move(pose, goal.local, budget)
			pose.local = true
		var movement: Vector2 = pose.position - original
		var rendered_distance := _render_motion(pose, agent, delta, previous_distance, previous_branch)
		# Slow idle steps at 1× can be only 0.05 px per frame; animate their feet.
		pose.walking = rendered_distance > 0.005
		pose.turning = absf(angle_difference(previous_angle, pose.angle)) > 0.001 and not pose.walking
		pose.gait += rendered_distance
		pose.working = goal.working and pose.branch == goal.branch and absf(pose.distance - goal.distance) < 2 and (goal.local == null or pose.position.distance_to(goal.local) <= 8)
		pose.work_key = int(goal.work_key) if pose.working else -1
		pose.dirt = goal.dirt and pose.working
		pose.processing = goal.processing and pose.local and goal.local != null and pose.position.distance_to(goal.local) <= 8
		pose.cleaning = goal.cleaning and pose.local and goal.local != null and pose.position.distance_to(goal.local) <= 8
		pose.nursing = goal.nursing and pose.local and goal.local != null and pose.position.distance_to(goal.local) <= 8
		pose.tending_stock = goal.tending_stock and pose.local and goal.local != null and pose.position.distance_to(goal.local) <= 8
		pose.mining = goal.mining and pose.working
		pose.farming = goal.farming and pose.working
		pose.hauling = goal.hauling and pose.branch == goal.branch and absf(pose.distance-goal.distance) <= 8
		pose.pulling = pose.hauling and agent.phase == "haul_return"
		pose.guarding = goal.guarding and pose.branch == goal.branch and absf(pose.distance - goal.distance) <= 8
		pose.role = colony.work_role(agent)
		pose.fighting = goal.fighting and pose.local and goal.local != null and pose.position.distance_to(goal.local) <= 8
		pose.attack_phase = fposmod(time * 3 + id * 0.37, 1.0)
		# Show food after the visible worker has reached the pickup area and
		# keep it until that same worker visibly arrives back at storage.
		var mining_pickup: bool = int(pose.branch) >= MINING_BRANCH_BASE and int(pose.branch) < RETAINED_BRANCH_BASE and pose.distance >= length(int(pose.branch)) - 24
		if agent.phase == "spoil":
			pose.cargo = true
			pose.cargo_kind = "soil"
		elif pose.cargo_kind == "soil":
			pose.cargo = false
			pose.cargo_kind = agent.get("cargo_kind", "plant")
		elif agent.cargo > 0 and (pose.cargo or (pose.branch <= -2 and pose.distance >= length(int(pose.branch)) - 24) or mining_pickup):
			pose.cargo = true
			pose.cargo_kind = agent.get("cargo_kind", "plant")
			if pose.cargo_kind == "plant":
				pose["cargo_style"] = colony.carried_plant_kind(agent)
			if agent.phase in ["mining_outbound", "mining_collect", "mining_return"]:
				pose["cargo_home"] = colony.storage_position(int(agent.slot))
		elif agent.cargo <= 0 and pose.cargo and pose.has("cargo_home") and pose.position.distance_to(pose.cargo_home) <= 24:
			# The mined load is deposited at the Mine, even when the next job
			# walks back along this same branch towards a different chamber.
			pose.cargo = false
			pose.erase("cargo_home")
		elif agent.cargo <= 0 and ((agent.phase in ["idle", "outbound", "digging", "carcass_outbound", "processing", "cleaning", "nursing", "tending_stock", "room_service", "mining_outbound"] and pose.branch > -2 and pose.branch < MINING_BRANCH_BASE) or agent.phase == "combat"):
			pose.cargo = false
			pose.erase("cargo_home")
	_initialized = true
