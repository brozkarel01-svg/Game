extends SceneTree

var failures := 0

class Harness extends Control:
	var map_scroll := 0.0
	var taps: Array[Vector2] = []
	var allow_input := true
	func handle_map_tap(point: Vector2) -> void:
		taps.append(point)
	func map_input_allowed() -> bool:
		return allow_input

class TestView extends WorldView:
	# Input tests exercise the real Control route while model/art tests cover
	# the renderer. A tiny host avoids depending on the game's open dialogs.
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _draw() -> void:
		pass

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func camera_math() -> void:
	var camera := MapCamera.new()
	check(is_equal_approx(camera.zoom, MapCamera.DEFAULT_ZOOM), "Default camera does not use the woodland framing")
	check(camera.world_to_view(Vector2(88, 551)).is_equal_approx(Vector2(110.8, 359.55)), "Default woodland framing moved the first chamber")
	camera.scroll.y = 220
	var anchor := Vector2(240, 200)
	var fixed := camera.view_to_world(anchor)
	camera.zoom_at(2, anchor)
	check(camera.world_to_view(fixed).distance_to(anchor) < 0.001, "Zoom moved the point under the player's fingers")
	for point in [Vector2(0, 196), Vector2(240, 551), Vector2(392, 911)]:
		check(camera.view_to_world(camera.world_to_view(point)).distance_to(point) < 0.001, "Camera transforms are not reciprocal")
	camera.pan_by(Vector2(-99999, -99999))
	check(camera.scroll.is_equal_approx(camera.max_scroll()), "Zoomed panning escaped the lower or right map boundary")
	camera.pan_by(Vector2(99999, 99999))
	check(camera.scroll.is_zero_approx(), "Zoomed panning escaped the upper or left map boundary")
	camera.fit_world()
	check(is_equal_approx(camera.zoom, MapCamera.MIN_ZOOM), "Overview does not fit the entire map")
	check(is_equal_approx(camera.world_to_view(Vector2(240, MapLayout.WORLD_TOP)).y, camera.padding().y), "Overview crops the surface")
	check(is_equal_approx(camera.world_to_view(Vector2(240, MapLayout.WORLD_BOTTOM)).y, MapLayout.VIEW_HEIGHT - camera.padding().y), "Overview crops the deepest soil")
	check(camera.visible_fraction() == 1 and camera.scroll_fraction() == 0, "Overview scrollbar reports an invalid range")
	check(is_equal_approx(camera.world_to_view(Vector2(240, 551)).x, 240), "Overview is not centred horizontally")
	camera.zoom_at(100, anchor)
	check(camera.zoom == MapCamera.MAX_ZOOM, "Zoom exceeded the detail limit")
	camera.zoom_at(0.00001, anchor)
	check(camera.zoom == MapCamera.MIN_ZOOM, "Zoom exceeded the overview limit")
	var before := camera.zoom
	camera.zoom_at(NAN, anchor)
	camera.zoom_at(-1, anchor)
	check(camera.zoom == before, "An invalid pinch corrupted the camera")

func touch(index: int, position_: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position_
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame

func finger_drag(index: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = to
	event.relative = to - from
	Input.parse_input_event(event)
	await process_frame

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame

func inputs() -> void:
	root.size = Vector2i(480, 900)
	var host := Harness.new()
	host.size = Vector2(480, 900)
	root.add_child(host)
	var map := TestView.new()
	map.controller = host
	map.position = Vector2(0, 196)
	map.size = Vector2(480, 399)
	host.add_child(map)
	await process_frame
	# The native touch bridge must produce exactly one map tap.
	var first_tap := map.world_to_view(Vector2(240, 551)) + map.position
	await touch(0, first_tap, true)
	await touch(0, first_tap, false)
	check(host.taps.size() == 1 and host.taps[0].distance_to(Vector2(240, 551)) < 0.01, "One native touch produced duplicate or mispositioned map taps")
	host.taps.clear()
	# Magnify with two actual touch indices; releasing them cannot build rooms.
	await touch(0, Vector2(160, 400), true)
	await touch(1, Vector2(320, 400), true)
	await finger_drag(0, Vector2(160, 400), Vector2(120, 400))
	await finger_drag(1, Vector2(320, 400), Vector2(360, 400))
	check(is_equal_approx(map.zoom, MapCamera.DEFAULT_ZOOM * 1.5), "Native two-finger pinch did not change magnification")
	await touch(0, Vector2(120, 400), false)
	await touch(1, Vector2(360, 400), false)
	check(host.taps.is_empty(), "Releasing a pinch accidentally constructed something")
	var target := Vector2(240, 450)
	var screen := map.world_to_view(target) + Vector2(0, 196)
	await touch(0, screen, true)
	await touch(0, screen, false)
	check(host.taps.size() == 1 and host.taps[0].distance_to(target) < 0.01, "A tap after pinching missed its world target")
	host.taps.clear()
	# A magnified map can be dragged sideways as well as vertically.
	var x_before := map.camera.scroll.x
	await touch(0, Vector2(300, 450), true)
	await finger_drag(0, Vector2(300, 450), Vector2(240, 400))
	await touch(0, Vector2(240, 400), false)
	check(map.camera.scroll.x > x_before and host.taps.is_empty(), "A magnified drag failed to pan horizontally or generated a tap")
	map.reset_camera()
	host.map_scroll = 300
	await click(map.world_to_view(Vector2(88, 711)) + map.position)
	check(host.taps.size() == 1 and host.taps[0].distance_to(Vector2(88, 711)) < 0.01, "Legacy scroll assignment no longer maps pointer input correctly")
	host.taps.clear()
	# Visible inspection/priority dialogs own the map area while open.
	host.allow_input = false
	await touch(0, Vector2(240, 400), true)
	await touch(0, Vector2(240, 400), false)
	check(host.taps.is_empty(), "A touch through a modal dialog triggered the map")
	host.allow_input = true
	# A second finger on the footer is not captured as part of a map pinch.
	await touch(0, Vector2(240, 400), true)
	await touch(1, Vector2(240, 850), true)
	check(map._touches.size() == 1 and is_equal_approx(map.zoom, MapCamera.DEFAULT_ZOOM), "Map captured a finger belonging to a HUD control")
	await touch(1, Vector2(240, 850), false)
	await touch(0, Vector2(240, 400), false)
	check(host.taps.size() == 1, "An unrelated footer touch cancelled the original map tap")
	host.free()

func _initialize() -> void:
	camera_math()
	call_deferred("run")

func run() -> void:
	await inputs()
	if failures == 0:
		print("PASS: anchored map zoom, overview and pan bounds, native pinch without construction, single-touch bridge, zoomed targeting and modal input")
	quit(0 if failures == 0 else 1)
