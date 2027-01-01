extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func _initialize() -> void:
	await process_frame
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.restore_on_start = false
	root.add_child(scene)
	for i in 3:
		await process_frame
	scene.colony.chamber_ready = true
	scene.world_view.queue_redraw()
	for i in 3:
		await process_frame
	var map: Control = scene.world_view
	var filter := map.get("_pixel_filter") as ColorRect
	var captions := map.get("_caption_layer") as Control
	check(filter != null and filter.material is ShaderMaterial, "The map has no palette filter")
	check(captions != null, "The map has no caption layer")
	if filter != null and captions != null:
		check(filter.mouse_filter == Control.MOUSE_FILTER_IGNORE and captions.mouse_filter == Control.MOUSE_FILTER_IGNORE, "A map overlay takes input")
		check(filter.position == Vector2.ZERO and filter.size == map.size and captions.size == map.size, "An overlay does not cover the map")
		check(captions.get_index() > filter.get_index() and not captions.show_behind_parent and not filter.show_behind_parent, "Text is filtered instead of drawn above the filter")
		check(not (map.get("_captions") as Array).is_empty(), "Map labels are not queued for the caption layer")
	var path := "res://scripts/pixel_map.gd"
	var palette: PackedStringArray = load(path).PALETTE if ResourceLoader.exists(path) else PackedStringArray()
	check(palette.size() > 1 and palette.size() <= 48, "The map palette must hold at most 48 colours")
	# Marks with a meaning must not turn into the tan used for rims and floors.
	var table := PixelMap.lut().get_image()
	var seen := func(c: Color) -> Color: return table.get_pixel(roundi(c.b * 23) * 24 + roundi(c.r * 23), roundi(c.g * 23))
	for ground in ["c4a071", "ac8f68", "a87642", "886747"]:
		check(seen.call(NestRenderer.WARNING_MARK) != seen.call(Color(ground)), "Warning marks look like ground " + ground)
	scene.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: pixel map filter, captions and palette")
	quit(1 if failures else 0)
