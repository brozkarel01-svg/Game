extends SceneTree

class TestRenderer extends NestRenderer:
	var test_offset := Vector2(-120, -240)
	var test_zoom := 0.5
	func world_offset() -> Vector2:
		return test_offset
	func view_zoom() -> float:
		return test_zoom

func _initialize() -> void:
	var renderer := TestRenderer.new()
	renderer.size = Vector2(480, 399)
	var visible := renderer.visible_world_rect(0)
	assert(visible == Rect2(240, 480, 960, 798), "Visible bounds must include both camera translation and scale")
	var crossing := PackedVector2Array([Vector2(-500, 750), Vector2(2000, 750)])
	var outside := PackedVector2Array([Vector2(-500, 1500), Vector2(2000, 1500)])
	assert(renderer.path_in_view(crossing, 8.5, visible), "A tunnel with both endpoints outside can cross the viewport")
	assert(not renderer.path_in_view(outside, 8.5, visible))
	assert(renderer.path_in_view(PackedVector2Array([Vector2(230, 600), Vector2(230, 800)]), 8.5, visible), "Banks just beyond the edge may still be visible")
	assert(renderer.room_in_view(Vector2(1210, 800), visible), "A room's visible doorway cannot be culled by its centre")
	assert(not renderer.room_in_view(Vector2(1500, 800), visible))
	renderer.culling_enabled = false
	assert(renderer.room_in_view(Vector2(1500, 800), visible) and renderer.path_in_view(outside, 8.5, visible))
	renderer.free()

	TunnelArt._cache.clear()
	var first_path := PackedVector2Array([Vector2.ZERO, Vector2(0, 30)])
	var first := TunnelArt._geometry(first_path, 8.5, 1)
	var first_key := hash([first_path, 8.5, 1])
	var second_key := 0
	for i in range(1, TunnelArt.CACHE_LIMIT):
		var route := PackedVector2Array([Vector2(i * 30, 0), Vector2(i * 30, 30)])
		if i == 1:
			second_key = hash([route, 8.5, i + 1])
		TunnelArt._geometry(route, 8.5, i + 1)
	assert(TunnelArt._cache.size() == TunnelArt.CACHE_LIMIT)
	assert(is_same(first, TunnelArt._geometry(first_path, 8.5, 1)), "Cached cross-sections must reuse generated geometry")
	TunnelArt._geometry(PackedVector2Array([Vector2(5000, 0), Vector2(5000, 30)]), 8.5, 999)
	assert(TunnelArt._cache.size() == TunnelArt.CACHE_LIMIT)
	assert(TunnelArt._cache.has(first_key) and not TunnelArt._cache.has(second_key), "Only the oldest unused entry should be evicted")
	var full := TunnelArt._visible_geometry(first_path, 8.5, 1, 1.0)
	assert(is_same(full, TunnelArt._visible_geometry(first_path, 8.5, 1, 1.0)), "Banks, floors and details must share their ribbon")
	var prefix := TunnelArt._visible_geometry(first_path, 8.5, 1, 0.5)
	assert(is_same(prefix, TunnelArt._visible_geometry(first_path, 8.5, 1, 0.5)))
	assert(not is_same(full, prefix), "A new excavation face replaces only its visible prefix")
	for i in 300:
		TunnelArt._geometry(PackedVector2Array([Vector2(i, 500), Vector2(i, 530)]), 8.5, 2000 + i)
		assert(TunnelArt._cache.size() == TunnelArt.CACHE_LIMIT, "Cache eviction must stay bounded without clearing the entire cache")
	TunnelArt._cache.clear()
	print("PASS: transformed viewport culling, crossing paths, doorway margins, bounded LRU cache and generated geometry reuse")
	quit()
