class_name NestUIArt
extends RefCounted

# Small original paper and wood textures. Nine-patch margins preserve their
# uneven inked edges while controls resize; the text stays a separate font.
static var _styles: Dictionary = {}

static func panel(kind: String = "paper") -> StyleBoxTexture:
	if _styles.has(kind):
		return _styles[kind]
	var base := Color("c9bd96")
	var edge := Color("746042")
	if kind == "paper_light":
		base = Color("dfd2ac")
		edge = Color("9b8359")
	elif kind == "paper_selected":
		base = Color("cfcea2")
		edge = Color("59623b")
	elif kind == "wood":
		base = Color("51472f")
		edge = Color("30291c")
	elif kind == "leaf":
		base = Color("667044")
		edge = Color("343e25")
	elif kind == "wood_dark":
		base = Color("332c20")
		edge = Color("241f18")
	var image := Image.create(384, 96, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in 96:
		for x in 384:
			var left := 2 + int(sin(y * 0.23) + sin(y * 0.71))
			var right := 381 - int(sin(y * 0.31) + sin(y * 0.67))
			var top := 2 + int(sin(x * 0.11) + sin(x * 0.37))
			var bottom := 93 - int(sin(x * 0.09) + sin(x * 0.33))
			var distance := mini(mini(x - left, right - x), mini(y - top, bottom - y))
			if distance < 0:
				continue
			var grain := float(posmod(x * 73 + y * 131 + x * y * 7, 59)) / 59.0 - 0.5
			var fibers := sin(y * 0.65 + sin(x * 0.021) * 2.0) * 0.014
			var shade := grain * 0.028 + fibers
			var color := base.lightened(maxf(shade, 0)).darkened(maxf(-shade, 0))
			if distance <= 1:
				color = edge
			elif distance <= 3:
				color = base.darkened(0.12)
			elif distance <= 5:
				color = base.lightened(0.06)
			image.set_pixel(x, y, color)
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(image)
	style.texture_margin_left = 10
	style.texture_margin_right = 10
	style.texture_margin_top = 10
	style.texture_margin_bottom = 10
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_styles[kind] = style
	return style
