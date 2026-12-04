extends SceneTree

# Offline import only. Pass the provider's actual grid metadata, never the
# original still's dimensions: source frame_width frame_height count columns
# fps output action_key. Runtime reads the resulting PNG and local catalog.
static func normalize_sheet(source: Image, frame_size: Vector2i, count: int, columns: int) -> Dictionary:
	if source == null or source.is_empty() or frame_size.x <= 0 or frame_size.y <= 0 or count < 2 or columns < 1 or columns > count:
		return {}
	var rows := ceili(float(count)/columns)
	if source.get_size() != Vector2i(frame_size.x*columns,frame_size.y*rows):
		return {}
	var frames_: Array[Image] = []
	var union := Rect2i()
	for index in count:
		var origin := Vector2i(index%columns,index/columns)*frame_size
		var frame := source.get_region(Rect2i(origin,frame_size))
		var used := frame.get_used_rect()
		if used.size == Vector2i.ZERO:
			return {}
		union = used if index == 0 else union.merge(used)
		frames_.append(frame)
	# One union box and one transform preserve feet, antennae, and the body's
	# relative position throughout the loop. Per-frame cropping makes it jump.
	var fit := minf(1.0,minf(38.0/union.size.x,24.0/union.size.y))
	var fitted := Vector2i(maxi(1,floori(union.size.x*fit)),maxi(1,floori(union.size.y*fit)))
	var anchor := Vector2i((40-fitted.x)/2,(28-fitted.y)/2)
	var result := Image.create(40*count,28,false,Image.FORMAT_RGBA8)
	result.fill(Color.TRANSPARENT)
	for index in count:
		var crop := frames_[index].get_region(union)
		crop.resize(fitted.x,fitted.y,Image.INTERPOLATE_NEAREST)
		result.blit_rect(crop,Rect2i(Vector2i.ZERO,fitted),anchor+Vector2i(index*40,0))
	return {"sheet":result,"source_union":union,"content_size":fitted}

func fail(message: String) -> void:
	push_error(message)
	quit(1)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 8:
		fail("Expected source frame_width frame_height count columns fps output action_key")
		return
	var size_ := Vector2i(int(args[1]),int(args[2]))
	var count := int(args[3])
	var columns := int(args[4])
	var fps := float(args[5])
	var output := str(args[6])
	var key := str(args[7])
	if fps <= 0 or count > 24 or key != "worker_dig" or not output.begins_with("res://assets/generated/") or not output.ends_with(".png"):
		fail("Invalid animation metadata or output; import worker_dig into assets/generated")
		return
	var source := Image.load_from_file(args[0])
	var imported := normalize_sheet(source,size_,count,columns)
	if imported.is_empty():
		fail("Provider metadata does not match the complete nonempty source grid")
		return
	if imported.sheet.save_png(output) != OK:
		fail("Could not save normalized animation")
		return
	var path_ := "res://assets/generated/provider_actions.json"
	var catalog: Dictionary = {}
	if FileAccess.file_exists(path_):
		var existing = JSON.parse_string(FileAccess.get_file_as_string(path_))
		if existing is Dictionary:
			catalog = existing
	catalog[key] = {"sheet":output,"frame_width":40,"frame_height":28,"frame_count":count,"fps":fps,"loop":true}
	var file := FileAccess.open(path_,FileAccess.WRITE)
	if file == null:
		fail("Could not save action metadata")
		return
	file.store_string(JSON.stringify(catalog,"\t")+"\n")
	print("Imported %s: %d frames, %.2f fps, 40x28 cells; shared source bounds %s" % [key,count,fps,imported.source_union])
	quit()
