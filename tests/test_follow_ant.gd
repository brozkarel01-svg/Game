extends SceneTree

var failures := 0
var host: Harness
var map: TestView
var first_id := -1

class Harness extends Control:
	var colony := Colony.new()
	var actor_motion := AntMotion.new()
	var map_scroll := 0.0
	var speed := 8
	var paused := true
	var taps: Array[Vector2] = []
	func handle_map_tap(point: Vector2) -> void:
		taps.append(point)
	func map_input_allowed() -> bool:
		return true

class TestView extends WorldView:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _draw() -> void:
		pass

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func fixture() -> void:
	host = Harness.new()
	host.size = Vector2(480, 900)
	root.add_child(host)
	host.colony.workers = 3
	host.colony.sync_agents()
	first_id = int(host.colony.agents[0].id)
	for agent in host.colony.agents:
		host.actor_motion.poses[int(agent.id)] = {
			"position": Vector2(-600, 300), "render_position": Vector2(300, 700)}
	map = TestView.new()
	map.controller = host
	map.position = Vector2(0, 196)
	map.size = Vector2(480, 399)
	host.add_child(map)

func touch(index: int, local: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = local + map.position
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame

func drag(index: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = to + map.position
	event.relative = to - from
	Input.parse_input_event(event)
	await process_frame

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(480, 900)
	fixture()
	await process_frame
	var original := host.colony.snapshot(false)
	var signals: Array[int] = []
	map.follow_changed.connect(func(id): signals.append(id))
	check(not map.follow_ant(99999), "An unknown ant started camera following")
	check(map.follow_ant(first_id), "A live stable ID could not be followed")
	check(map.world_to_view(Vector2(300, 700)).distance_to(map.size * 0.5) < 0.001,
		"Camera centered the simulation target instead of the rendered ant")
	var before := map.camera.scroll
	host.colony.agents.reverse()
	host.actor_motion.poses[first_id].position = Vector2(900, 1100)
	host.actor_motion.poses[first_id].render_position = Vector2(312, 704)
	map.update_follow_camera()
	check(map.followed_ant_id == first_id, "Reordering workers changed the followed ant")
	check((map.camera.scroll - before).distance_to(Vector2(12, 4)) < 0.001,
		"Camera did not move continuously with the rendered pose")
	host.colony.agents.reverse()
	check(host.colony.snapshot(false) == original and host.paused and host.speed == 8,
		"Following changed the colony, pause or speed")
	map.update_follow_camera()
	check(signals == [first_id], "Unchanged follow updates emitted redundant state changes")
	host.actor_motion.poses[first_id].render_position = MapCamera.WORLD.end
	map.update_follow_camera()
	check(map.camera.scroll.is_equal_approx(map.camera.max_scroll()), "Following escaped the bottom/right world edge")
	host.actor_motion.poses[first_id].render_position = MapCamera.WORLD.position
	map.update_follow_camera()
	check(map.camera.scroll.is_zero_approx(), "Following escaped the top/left world edge")
	host.actor_motion.poses[first_id].render_position = Vector2(300, 700)
	map.update_follow_camera()
	# A simple touch does not cancel follow or slide the map under the pointer.
	await touch(0, Vector2(240, 200), true)
	before = map.camera.scroll
	host.actor_motion.poses[first_id].render_position += Vector2(10, 0)
	map.update_follow_camera()
	check(map.camera.scroll == before and map.followed_ant_id == first_id,
		"A held pointer let follow move the map underneath it")
	await touch(0, Vector2(240, 200), false)
	check(map.followed_ant_id == first_id and host.taps.size() == 1, "A tap incorrectly canceled follow")
	map.update_follow_camera()
	check(map.world_to_view(host.actor_motion.poses[first_id].render_position).distance_to(map.size * 0.5) < 0.001,
		"Follow did not resume after the tap")
	host.taps.clear()
	await touch(0, Vector2(240, 200), true)
	await drag(0, Vector2(240, 200), Vector2(210, 200))
	check(map.followed_ant_id == -1, "One-finger map dragging did not stop follow")
	before = map.camera.scroll
	await touch(0, Vector2(210, 200), false)
	map.update_follow_camera()
	check(map.camera.scroll == before and host.taps.is_empty(), "A canceled follow snapped back or turned a drag into a tap")
	check(map.follow_ant(first_id), "Follow could not restart after dragging")
	await touch(0, Vector2(180, 200), true)
	await touch(1, Vector2(300, 200), true)
	check(map.followed_ant_id == -1, "A two-finger pinch did not take camera control")
	await touch(0, Vector2(180, 200), false)
	await touch(1, Vector2(300, 200), false)
	map.follow_ant(first_id)
	map.zoom_at(1.2, map.size * 0.5)
	check(map.followed_ant_id == -1, "Manual zoom did not stop follow")
	map.follow_ant(first_id)
	map.fit_world()
	check(map.followed_ant_id == -1 and is_equal_approx(map.zoom, MapCamera.MIN_ZOOM), "Overview did not stop follow")
	map.reset_camera()
	map.follow_ant(first_id)
	host.map_scroll += 20
	map.update_follow_camera()
	check(map.followed_ant_id == -1, "A manual scroll control did not stop follow")
	map.follow_ant(first_id)
	# The death check must use the live colony even if a visual pose lingers.
	host.colony.agents.remove_at(0)
	map.update_follow_camera()
	check(map.followed_ant_id == -1, "A dead ant's lingering pose kept the camera following")
	var remaining_id := int(host.colony.agents[0].id)
	map.follow_ant(remaining_id)
	var replacement := Colony.new()
	replacement.workers = 3
	replacement.sync_agents()
	host.colony = replacement
	map.update_follow_camera()
	check(map.followed_ant_id == -1, "A new colony reused the old followed stable ID")
	map.follow_ant(remaining_id)
	host.actor_motion.poses.erase(remaining_id)
	map.update_follow_camera()
	check(map.followed_ant_id == -1, "A missing rendered ant kept the camera following")
	host.free()
	if failures == 0:
		print("PASS: stable-ID rendered-ant follow, unchanged simulation/pause/speed, clamped edges, touch/zoom/overview/manual takeover, death and colony replacement")
	quit(0 if failures == 0 else 1)
