class_name WorldView
extends NestRenderer

signal camera_changed
signal follow_changed(stable_id: int)

var camera := MapCamera.new()
var followed_ant_id: int:
	get: return _followed_ant_id
var _followed_ant_id := -1
var _followed_colony: Colony
var zoom: float:
	get: return camera.zoom
var _pressed := false
var _dragging := false
var _press_point := Vector2.ZERO
var _press_scroll := Vector2.ZERO
var _touches: Dictionary = {}
var _single_start := Vector2.ZERO
var _single_scroll := Vector2.ZERO
var _touch_dragging := false
var _gesture_had_pinch := false
var _pinch_center := Vector2.ZERO
var _pinch_distance := 0.0
var _moving_draft := false
var _had_draft_on_press := false
var _draft_offset := Vector2.ZERO

func _sync_camera() -> void:
	if size.x > 0 and size.y > 0:
		camera.viewport_size = size
	# Older callers and saves keep the familiar vertical offset at scale 1.
	# Only presentation owns horizontal panning and magnification.
	if controller != null:
		if _followed_ant_id >= 0 and not is_equal_approx(camera.scroll.y, float(controller.map_scroll)):
			# Legacy/manual scroll controls also take the camera back from follow.
			stop_following()
		camera.scroll.y = float(controller.map_scroll)
	camera.clamp_position()

func _has_live_ant(stable_id: int) -> bool:
	if controller == null or stable_id < 1:
		return false
	for agent in colony.agents:
		if int(agent.id) == stable_id:
			return true
	return false

func follow_ant(stable_id: int) -> bool:
	if not _has_live_ant(stable_id) or not actor_motion.poses.has(stable_id):
		return false
	var pose: Dictionary = actor_motion.poses[stable_id]
	var point: Vector2 = pose.get("render_position", pose.get("position", Vector2.INF))
	if not point.is_finite():
		return false
	_sync_camera()
	cancel_gesture(false)
	var changed := _followed_ant_id != stable_id or _followed_colony != colony
	_followed_ant_id = stable_id
	_followed_colony = colony
	update_follow_camera()
	if changed:
		follow_changed.emit(_followed_ant_id)
	return _followed_ant_id == stable_id

func stop_following() -> void:
	if _followed_ant_id < 0:
		return
	_followed_ant_id = -1
	_followed_colony = null
	follow_changed.emit(-1)

# The controller calls this after AntMotion.update, so the camera and the ant
# use the same rendered pose, including its gradual turn/lane adjustments.
# Following never advances the simulation or changes assignments or speed.
func update_follow_camera() -> void:
	if _followed_ant_id < 0:
		return
	if controller == null or colony != _followed_colony or not _has_live_ant(_followed_ant_id) or not actor_motion.poses.has(_followed_ant_id):
		stop_following()
		return
	_sync_camera()
	if _followed_ant_id < 0:
		return
	# Hold the framing from pointer-down until release/drag recognition. A tap
	# can still inspect an ant without the map moving underneath that pointer.
	if _pressed or not _touches.is_empty():
		return
	var pose: Dictionary = actor_motion.poses[_followed_ant_id]
	var point: Vector2 = pose.get("render_position", pose.get("position", Vector2.INF))
	if not point.is_finite():
		stop_following()
		return
	var before := camera.scroll
	camera.pan_by(camera.viewport_size * 0.5 - camera.world_to_view(point))
	if not camera.scroll.is_equal_approx(before):
		_commit_camera()

func _commit_camera() -> void:
	controller.map_scroll = camera.scroll.y
	queue_redraw()
	camera_changed.emit()

func world_offset() -> Vector2:
	_sync_camera()
	return camera.offset()

func view_zoom() -> float:
	return camera.zoom

func world_to_view(point: Vector2) -> Vector2:
	_sync_camera()
	return camera.world_to_view(point)

func view_to_world(point: Vector2) -> Vector2:
	_sync_camera()
	return camera.view_to_world(point)

func zoom_at(factor: float, anchor: Vector2) -> void:
	stop_following()
	_sync_camera()
	camera.zoom_at(factor, anchor)
	_commit_camera()

func reset_camera() -> void:
	stop_following()
	camera.reset()
	cancel_gesture()
	_commit_camera()

func fit_world() -> void:
	stop_following()
	_sync_camera()
	camera.fit_world()
	cancel_gesture(false)
	_commit_camera()

func fit_colony() -> void:
	fit_world()

func scroll_fraction() -> float:
	_sync_camera()
	return camera.scroll_fraction()

func visible_fraction() -> float:
	_sync_camera()
	return camera.visible_fraction()

func cancel_gesture(clear_preview: bool = true) -> void:
	_pressed = false
	_dragging = false
	_touches.clear()
	_touch_dragging = false
	_gesture_had_pinch = false
	_pinch_distance = 0.0
	_moving_draft = false
	if clear_preview:
		_clear_preview()

func _update_preview(local: Vector2) -> void:
	if controller != null and controller.has_method("update_placement_preview"):
		controller.update_placement_preview(view_to_world(local))
		queue_redraw()

func _clear_preview() -> void:
	if controller != null and controller.has_method("clear_placement_preview"):
		controller.clear_placement_preview()
		queue_redraw()

func _map_input_allowed() -> bool:
	if not is_visible_in_tree() or controller == null:
		return false
	if controller.has_method("map_input_allowed"):
		return controller.map_input_allowed()
	# A small standalone harness can use the camera without the game dialogs.
	for child in controller.get_children():
		if child is Window and child.visible:
			return false
	return true

func _local_touch(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * point

func _begin_single_preview(local: Vector2) -> void:
	_had_draft_on_press = controller.has_method("draft_hit") and not controller.placement_preview.is_empty()
	_moving_draft = controller.has_method("draft_hit") and controller.draft_hit(view_to_world(local))
	_draft_offset = Vector2(controller.placement_preview.center)-view_to_world(local) if _moving_draft else Vector2.ZERO
	if not _had_draft_on_press:
		_update_preview(local)

func _move_draft(local: Vector2) -> void:
	stop_following()
	controller.update_placement_preview(view_to_world(local)+_draft_offset)
	queue_redraw()

func _discard_transient_preview() -> void:
	if not _had_draft_on_press:
		_clear_preview()

func _begin_pinch() -> void:
	stop_following()
	_discard_transient_preview()
	_moving_draft = false
	var values := _touches.values()
	_pinch_center = (Vector2(values[0]) + Vector2(values[1])) * 0.5
	_pinch_distance = maxf(Vector2(values[0]).distance_to(values[1]), 1.0)
	_gesture_had_pinch = true
	_touch_dragging = true
	_pressed = false
	_dragging = false

func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if not _map_input_allowed():
		cancel_gesture()
		return
	var local := _local_touch(event.position)
	if event is InputEventScreenTouch:
		if event.pressed:
			# A finger on a HUD control belongs to that control, even when a
			# different finger is already exploring the map.
			if not Rect2(Vector2.ZERO, size).has_point(local):
				return
			if controller.has_method("map_pointer_blocked") and controller.map_pointer_blocked(event.position):
				return
			_sync_camera()
			if _touches.is_empty():
				_single_start = local
				_single_scroll = camera.scroll
				_touch_dragging = false
				_gesture_had_pinch = false
			_touches[event.index] = local
			if _touches.size() == 1:
				_begin_single_preview(local)
			_pressed = false
			if _touches.size() >= 2:
				_begin_pinch()
		elif _touches.has(event.index):
			var tap: bool = _touches.size() == 1 and not _touch_dragging and not _gesture_had_pinch and not event.canceled
			if event.canceled:
				_discard_transient_preview()
			_touches.erase(event.index)
			if _touches.size() >= 2:
				_begin_pinch()
			elif _touches.size() == 1:
				_single_start = _touches.values()[0]
				_single_scroll = camera.scroll
				_touch_dragging = true
			else:
				# Mouse emulation may deliver a release after this raw touch.
				# No mouse press was accepted, so it cannot create a second tap.
				_pressed = false
				_touch_dragging = false
				_gesture_had_pinch = false
				_pinch_distance = 0.0
				if tap and not _moving_draft and Rect2(Vector2.ZERO, size).has_point(local):
					controller.handle_map_tap(view_to_world(local))
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _touches.has(event.index):
		var previous: Vector2 = _touches[event.index]
		_touches[event.index] = local
		_sync_camera()
		if _touches.size() >= 2:
			var values := _touches.values()
			var center: Vector2 = (Vector2(values[0]) + Vector2(values[1])) * 0.5
			var distance := maxf(Vector2(values[0]).distance_to(values[1]), 1.0)
			camera.zoom_at(distance / maxf(_pinch_distance, 1.0), _pinch_center)
			camera.pan_by(center - _pinch_center)
			_pinch_center = center
			_pinch_distance = distance
			_commit_camera()
		elif _moving_draft:
			_touch_dragging = true
			_move_draft(local)
		elif _touch_dragging:
			stop_following()
			_discard_transient_preview()
			camera.pan_by(local - previous)
			_commit_camera()
		elif local.distance_to(_single_start) >= 8:
			stop_following()
			_discard_transient_preview()
			_touch_dragging = true
			camera.scroll = _single_scroll
			camera.pan_by(local - _single_start)
			_commit_camera()
		else:
			# Finger jitter below the pan threshold is still a new placement
			# position, especially when the wide map is zoomed far out.
			if not _had_draft_on_press:
				_update_preview(local)
		get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if not _map_input_allowed():
		cancel_gesture()
		return
	# Native touches are handled above so a two-finger gesture cannot become
	# a pair of construction taps through Godot's mouse-emulation bridge.
	if not _touches.is_empty():
		accept_event()
		return
	if event is InputEventMagnifyGesture:
		_discard_transient_preview()
		_pressed = false
		_dragging = true
		zoom_at(event.factor, event.position)
		accept_event()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.ctrl_pressed:
				zoom_at(1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2, event.position)
			else:
				stop_following()
				_sync_camera()
				camera.pan_by(Vector2(0, 65 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -65))
				_commit_camera()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_sync_camera()
				_pressed = true
				_dragging = false
				_press_point = event.position
				_press_scroll = camera.scroll
				_begin_single_preview(event.position)
			elif _pressed:
				_pressed = false
				if not _dragging and not _moving_draft and Rect2(Vector2.ZERO, size).has_point(event.position):
					controller.handle_map_tap(view_to_world(event.position))
				_dragging = false
			accept_event()
	elif event is InputEventMouseMotion and _pressed:
		if _moving_draft:
			_dragging = true
			_move_draft(event.position)
		elif event.position.distance_to(_press_point) >= 8 or _dragging:
			stop_following()
			_dragging = true
			_discard_transient_preview()
			_sync_camera()
			camera.scroll = _press_scroll
			camera.pan_by(event.position - _press_point)
			_commit_camera()
		elif not _had_draft_on_press:
			_update_preview(event.position)
		accept_event()
