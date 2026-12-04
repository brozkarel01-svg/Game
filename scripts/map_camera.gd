class_name MapCamera
extends RefCounted

# Camera state is presentation only: zoom never changes the colony clock or
# the world positions stored in a save. The smallest scale fits the whole map.
const WORLD := Rect2(MapLayout.WORLD_LEFT, MapLayout.WORLD_TOP, MapLayout.WORLD_WIDTH, MapLayout.WORLD_BOTTOM - MapLayout.WORLD_TOP)
const VIEW_SIZE := Vector2(480, MapLayout.VIEW_HEIGHT)
const MIN_ZOOM := minf(VIEW_SIZE.x / WORLD.size.x, VIEW_SIZE.y / WORLD.size.y)
const MAX_ZOOM := 3.0
const DEFAULT_ZOOM := 0.85
const DEFAULT_SCROLL := Vector2(240.0 - WORLD.position.x - VIEW_SIZE.x / (2.0 * DEFAULT_ZOOM), 0)
var zoom := DEFAULT_ZOOM
var scroll := DEFAULT_SCROLL
var viewport_size := VIEW_SIZE

func padding() -> Vector2:
	return Vector2(maxf(0, (viewport_size.x - WORLD.size.x * zoom) * 0.5), maxf(0, (viewport_size.y - WORLD.size.y * zoom) * 0.5))

func max_scroll() -> Vector2:
	return Vector2(maxf(0, WORLD.size.x - viewport_size.x / zoom), maxf(0, WORLD.size.y - viewport_size.y / zoom))

func clamp_position() -> void:
	var limit := max_scroll()
	scroll = Vector2(clampf(scroll.x, 0, limit.x), clampf(scroll.y, 0, limit.y))

func offset() -> Vector2:
	return padding() - (WORLD.position + scroll) * zoom

func world_to_view(point: Vector2) -> Vector2:
	return point * zoom + offset()

func view_to_world(point: Vector2) -> Vector2:
	return (point - offset()) / zoom

func pan_by(view_delta: Vector2) -> void:
	if not view_delta.is_finite():
		return
	scroll -= view_delta / zoom
	clamp_position()

func zoom_at(factor: float, anchor: Vector2) -> void:
	if not is_finite(factor) or factor <= 0 or not anchor.is_finite():
		return
	var fixed_world_point := view_to_world(anchor)
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	scroll = fixed_world_point - WORLD.position - (anchor - padding()) / zoom
	clamp_position()

func reset() -> void:
	zoom = DEFAULT_ZOOM
	scroll = Vector2(240.0 - WORLD.position.x - viewport_size.x / (2.0 * zoom), 0)
	clamp_position()

func fit_world() -> void:
	zoom = minf(viewport_size.x / WORLD.size.x, viewport_size.y / WORLD.size.y)
	zoom = clampf(zoom, MIN_ZOOM, MAX_ZOOM)
	scroll = Vector2.ZERO

func visible_fraction() -> float:
	return clampf(viewport_size.y / (WORLD.size.y * zoom), 0, 1)

func scroll_fraction() -> float:
	var limit := max_scroll().y
	return clampf(scroll.y / limit, 0, 1) if limit > 0.0001 else 0.0
