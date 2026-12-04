class_name EnvironmentLayer
extends Node2D

# Soil and the non-harvestable woodland are static; resource tree crowns and
# surface plants are drawn live above them. Share five world-resolution tiles
# across scenes instead of submitting every distant tree/root on every frame.
# Five 480x1272 RGBA8 textures use 12.2 MB; only one temporary viewport and one
# readback image exist at a time while building them. Headless tests retain the
# original vector draw list because Dummy rendering cannot produce images.
const TILE_WIDTH := 480
const WORLD_HEIGHT := int(MapLayout.WORLD_BOTTOM - MapLayout.WORLD_TOP)
const TILE_COUNT := int(ceil(MapLayout.WORLD_WIDTH / TILE_WIDTH))
static var _tiles: Array[Texture2D] = []
static var _tile_bytes := 0
static var _bake_job: WeakRef
static var _raster_disabled := false
var _vector_draws := 0
var _raster_draws := 0

static func cache_info() -> Dictionary:
	var job: Object = _bake_job.get_ref() if _bake_job != null else null
	return {"ready": _tiles.size() == TILE_COUNT, "tiles": _tiles.size(),
		"bytes": _tile_bytes, "size": Vector2i(int(MapLayout.WORLD_WIDTH), WORLD_HEIGHT),
		"baking": is_instance_valid(job),
		"viewports": 1 if is_instance_valid(job) and is_instance_valid(job.viewport) else 0}

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(DisplayServer.get_name() != "headless" and not _raster_disabled and _tiles.size() < TILE_COUNT)

func _request_bake() -> void:
	if _raster_disabled or _tiles.size() == TILE_COUNT:
		return
	if _bake_job != null and is_instance_valid(_bake_job.get_ref()):
		return
	# A temporary root-owned job can finish even if New colony closes the
	# requesting scene. Its signal callbacks disconnect automatically on quit.
	var job: Node = load("res://scripts/environment_raster_job.gd").new()
	_bake_job = weakref(job)
	get_tree().root.add_child(job)

func _process(_delta: float) -> void:
	if _tiles.size() == TILE_COUNT:
		set_process(false)
		queue_redraw()
	elif _raster_disabled:
		set_process(false)
	else:
		# Weak ownership never retains an abandoned scene or completed job.
		_request_bake()

func _draw() -> void:
	if _tiles.size() == TILE_COUNT:
		_raster_draws += 1
		for index in _tiles.size():
			draw_texture(_tiles[index], Vector2(MapLayout.WORLD_LEFT + index * TILE_WIDTH, MapLayout.WORLD_TOP))
	else:
		# The original complete background stays visible during the short
		# bake. Colony/UI/ants are always rendered live in their own layers.
		_vector_draws += 1
		EnvironmentArt.draw(self)
