extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(480, 399)
	var layer := EnvironmentLayer.new()
	layer.position = Vector2(250, -MapLayout.WORLD_TOP)
	root.add_child(layer)
	await process_frame
	if DisplayServer.get_name() == "headless":
		for i in 5:
			await process_frame
		var fallback := EnvironmentLayer.cache_info()
		check(fallback.size == Vector2i(2400, 1272) and EnvironmentLayer.TILE_COUNT == 5, "Raster specification exceeds the bounded world/tile budget")
		check(not fallback.ready and fallback.tiles == 0 and fallback.bytes == 0 and not fallback.baking, "Dummy renderer allocated or waited for a raster it cannot produce")
		check(layer._vector_draws == 1 and not layer.is_processing(), "Headless fallback did not retain its original terrain draw list")
		layer.free()
		if failures == 0:
			print("PASS: bounded raster specification and retained headless fallback without viewports or per-frame cache work")
		quit(0 if failures == 0 else 1)
		return
	await RenderingServer.frame_post_draw
	var original := root.get_texture().get_image()
	check(layer._vector_draws >= 1, "Terrain was blank while its raster was being prepared")
	# Closing a scene during upload must not retain its viewport or leave a
	# global bake lock. A replacement resumes only the missing shared tiles.
	var partial := EnvironmentLayer.cache_info()
	if partial.tiles < EnvironmentLayer.TILE_COUNT:
		layer.free()
		layer = EnvironmentLayer.new()
		layer.position = Vector2(250, -MapLayout.WORLD_TOP)
		root.add_child(layer)
		await process_frame
	for frame in 180:
		var info := EnvironmentLayer.cache_info()
		if info.ready and not info.baking:
			break
		await process_frame
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var cached := root.get_texture().get_image()
	var info := EnvironmentLayer.cache_info()
	check(info.ready and info.tiles == 5, "Native woodland did not finish its five shared raster tiles")
	check(info.size == Vector2i(2400, 1272) and info.bytes == 2400 * 1272 * 4 and info.bytes <= 16 * 1024 * 1024, "Terrain raster exceeded the fixed RGBA memory budget")
	check(not info.baking and info.viewports == 0 and layer.get_child_count() == 0, "Completed bake retained an updating viewport or painter")
	check(not layer.is_processing() and layer._raster_draws > 0, "Completed terrain cache kept per-frame bake work or never rendered")
	# Compare actual native vector pixels to the raster at one world pixel per
	# display pixel. Tiny 8-bit render-target roundoff is allowed, palette drift
	# or seams are not. This scene has no UI, ants, simulation or animation.
	var total_error := 0.0
	var max_error := 0.0
	var samples := 0
	var edge_roundoffs := 0
	for y in range(0, 399, 3):
		for x in range(0, 480, 3):
			var a := original.get_pixel(x, y)
			var b := cached.get_pixel(x, y)
			var error := maxf(absf(a.r-b.r), maxf(absf(a.g-b.g), absf(a.b-b.b)))
			total_error += error
			max_error = maxf(max_error, error)
			if error > 2.1 / 255.0:
				# The GL viewport matrix can round a single antialiased edge
				# sample differently. Its color must stay within the original
				# immediate pixel neighborhood, never a new soil/leaf palette.
				var low := Vector3(a.r, a.g, a.b)
				var high := low
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var near := original.get_pixel(clampi(x + dx, 0, 479), clampi(y + dy, 0, 398))
						low = low.min(Vector3(near.r, near.g, near.b))
						high = high.max(Vector3(near.r, near.g, near.b))
				var color := Vector3(b.r, b.g, b.b)
				check(color.x >= low.x - 2.1/255 and color.y >= low.y - 2.1/255 and color.z >= low.z - 2.1/255 and color.x <= high.x + 2.1/255 and color.y <= high.y + 2.1/255 and color.z <= high.z + 2.1/255, "Raster introduced a color outside the original local palette")
				edge_roundoffs += 1
			samples += 1
	check(edge_roundoffs <= 3 and total_error / samples <= 0.01 / 255.0, "Raster changed the woodland geometry/palette or introduced a visible tile seam")
	print("RASTER_PIXEL_DIFF maximum=", max_error, " mean=", total_error / samples, " isolated_edge_roundoffs=", edge_roundoffs)
	var counts := Vector2i(layer._vector_draws, layer._raster_draws)
	for i in 6:
		layer.position += Vector2(17, 9)
		layer.scale *= 1.03
		await process_frame
	check(Vector2i(layer._vector_draws, layer._raster_draws) == counts, "Camera motion rebuilt the raster or vector draw list")
	var second := EnvironmentLayer.new()
	root.add_child(second)
	await process_frame
	await process_frame
	var reused := EnvironmentLayer.cache_info()
	check(reused == info and second._vector_draws == 0 and second._raster_draws == 1 and not second.is_processing() and second.get_child_count() == 0, "A second scene duplicated the shared terrain cache or bake viewport")
	layer.free()
	second.free()
	original = null
	cached = null
	await process_frame
	if failures == 0:
		print("PASS: native terrain raster preserves vector pixels, uses five shared RGBA tiles/12.2MB, releases its viewport, reuses across scenes and stays retained during camera transforms")
	quit(0 if failures == 0 else 1)

func _initialize() -> void:
	call_deferred("run")
