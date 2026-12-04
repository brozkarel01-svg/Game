extends Node

# A short-lived baker owned by SceneTree.root, never by a game scene. Callback
# connections automatically disappear when the tree exits; no suspended await
# can resume on a freed EnvironmentLayer after New colony or a scene reload.
var viewport: SubViewport
var _painter: Node2D
var _index := 0
var _first_frame := true
var _tile_width := 0

class RasterPainter extends Node2D:
	func _draw() -> void:
		EnvironmentArt.draw(self)

func _ready() -> void:
	name = "EnvironmentRasterJob"
	_index = EnvironmentLayer._tiles.size()
	viewport = SubViewport.new()
	viewport.name = "TerrainBake"
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.gui_disable_input = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	_painter = RasterPainter.new()
	_painter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.add_child(_painter)
	RenderingServer.frame_post_draw.connect(_after_draw)
	_prepare_tile()

func _prepare_tile() -> void:
	var world_x := MapLayout.WORLD_LEFT + _index * EnvironmentLayer.TILE_WIDTH
	_tile_width = mini(EnvironmentLayer.TILE_WIDTH, int(MapLayout.WORLD_RIGHT - world_x))
	# One pixel of bleed on either side preserves antialiased strokes at a
	# tile boundary; only the exact 480px core is retained in the cache.
	viewport.size = Vector2i(_tile_width + 2, EnvironmentLayer.WORLD_HEIGHT)
	_painter.position = Vector2(1 - world_x, -MapLayout.WORLD_TOP)
	_painter.queue_redraw()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _after_draw() -> void:
	# Allow the viewport's initial allocation to complete. Later tiles reuse
	# that same framebuffer and are read only after their UPDATE_ONCE frame.
	if _first_frame:
		_first_frame = false
		return
	var pixels := viewport.get_texture().get_image()
	if pixels == null or pixels.is_empty() or pixels.get_size() != viewport.size:
		EnvironmentLayer._raster_disabled = true
		EnvironmentLayer._tiles.clear()
		EnvironmentLayer._tile_bytes = 0
		push_warning("Terrain raster is unavailable; retaining the woodland vector layer.")
		_finish()
		return
	pixels = pixels.get_region(Rect2i(1, 0, _tile_width, EnvironmentLayer.WORLD_HEIGHT))
	if pixels.get_format() != Image.FORMAT_RGBA8:
		pixels.convert(Image.FORMAT_RGBA8)
	EnvironmentLayer._tile_bytes += pixels.get_data().size()
	EnvironmentLayer._tiles.append(ImageTexture.create_from_image(pixels))
	pixels = null
	_index += 1
	if _index == EnvironmentLayer.TILE_COUNT:
		_finish()
	else:
		_prepare_tile()

func _finish() -> void:
	RenderingServer.frame_post_draw.disconnect(_after_draw)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# The single viewport/painter are children and are freed with this job.
	queue_free()
