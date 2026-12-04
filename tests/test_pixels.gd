extends SceneTree
const Ant = preload("res://scripts/pixel_ant.gd")

func _initialize() -> void:
	var workers = Ant.frames()
	var queens = Ant.frames(true)
	assert(workers.size() == Ant.WALK_FRAMES + Ant.IDLE_FRAMES and queens.size() == workers.size())
	var sheet := Image.create(40 * workers.size(), 28 * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("c0a070"))
	for row in 2:
		var frames: Array = workers if row == 0 else queens
		for i in frames.size():
			var sprite: Image = frames[i].get_image()
			assert(sprite.get_width() == 40 and sprite.get_height() == 28)
			sheet.blend_rect(sprite, Rect2i(0, 0, 40, 28), Vector2i(i * 40, row * 28))
	assert(workers[0].get_image().get_data() != workers[1].get_image().get_data())
	assert(workers[Ant.WALK_FRAMES].get_image().get_data() != workers[Ant.WALK_FRAMES + 1].get_image().get_data())
	assert(workers[0].get_image().get_data() != queens[0].get_image().get_data())
	assert(sheet.save_png("/workspace/pixel-ants-preview.png") == OK)
	print("PASS: original pixel sprites, 12 walk + 4 idle frames, distinct queen; preview saved")
	quit()
