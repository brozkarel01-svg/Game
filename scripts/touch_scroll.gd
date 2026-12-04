class_name TouchScroll
extends ScrollContainer

# Content drags belong to the list, even when they began over a selectable
# card. A fresh press restores activation; the release of a drag never does.
const DRAG_DISTANCE := 8.0
var _pointer := -1
var _origin := Vector2.ZERO
var _initial_scroll := 0
var _dragging := false
var _block_activation := false

func _ready() -> void:
	# This component handles content dragging. Wheel input and the native
	# scrollbar retain their normal behaviour.
	scroll_deadzone = 1000000
	set_process_input(true)
	get_window().visibility_changed.connect(_cancel_pointer)

func _cancel_pointer() -> void:
	_block_activation = _block_activation or _dragging
	_pointer = -1
	_dragging = false

func activation_allowed() -> bool:
	return not _block_activation

func _local_point(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * point

func _over_bar(local: Vector2) -> bool:
	var bar := get_v_scroll_bar()
	return bar.is_visible_in_tree() and bar.get_rect().has_point(local)

func _begin(point: Vector2, pointer: int) -> void:
	var local := _local_point(point)
	if not Rect2(Vector2.ZERO,size).has_point(local):
		return
	_block_activation = false
	if _over_bar(local):
		return
	_pointer = pointer
	_origin = local
	_initial_scroll = scroll_vertical
	_dragging = false

func _move(point: Vector2) -> void:
	var local := _local_point(point)
	if not _dragging and local.distance_to(_origin) < DRAG_DISTANCE:
		return
	_dragging = true
	_block_activation = true
	var bar := get_v_scroll_bar()
	scroll_vertical = int(clampf(_initial_scroll- (local.y-_origin.y),0,maxf(0,bar.max_value-bar.page)))
	get_viewport().set_input_as_handled()

func _end() -> void:
	if _dragging:
		get_viewport().set_input_as_handled()
	_pointer = -1
	_dragging = false

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_pointer = -1
		_dragging = false
		return
	if event is InputEventKey and event.is_action_pressed("ui_accept") and _pointer == -1:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			_block_activation = false
	elif event is InputEventScreenTouch:
		if event.pressed and _pointer < 0:
			_begin(event.position,event.index)
		elif not event.pressed and _pointer == event.index:
			_end()
	elif event is InputEventScreenDrag and event.index == _pointer:
		_move(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _pointer < 0:
			_begin(event.position,-2)
		elif not event.pressed and _pointer == -2:
			_end()
	elif event is InputEventMouseMotion and _pointer == -2:
		_move(event.position)
