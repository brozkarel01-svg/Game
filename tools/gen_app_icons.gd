extends SceneTree

func _initialize() -> void:
	var source := FileAccess.get_file_as_string("res://assets/icon.svg")
	for size_ in [180,192,512]:
		var icon := Image.new()
		assert(icon.load_svg_from_string(source,float(size_)/512.0) == OK)
		assert(icon.get_size() == Vector2i(size_,size_))
		assert(icon.save_png("res://web/app-icon-%d.png" % size_) == OK)
	print("PASS: original app icons at 180, 192 and 512 px")
	quit()
