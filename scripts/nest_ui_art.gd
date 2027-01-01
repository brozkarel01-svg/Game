class_name NestUIArt
extends RefCounted

# Pixel frames and the pixel font. A frame is a tiny nine-patch: one dark
# outline pixel, a one-pixel bevel and a flat fill, with stepped corners.
# Controls must sample it with nearest filtering.
const ART_SIZE := 12
const ART_PIXEL := 2 # Logical units per art pixel.
# VT323 draws small for its point size.
const PIXEL_FONT_SCALE := 1.25
const PIXEL_FONT_PATH := "res://assets/fonts/vt323-latin-400-normal.ttf"

static var _styles: Dictionary = {}
static var _pixel_font: FontFile

# Headings, buttons and numbers only; reading text keeps the default font.
static func pixel_font() -> Font:
	if _pixel_font == null:
		_pixel_font = load(PIXEL_FONT_PATH)
		_pixel_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_pixel_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		# No fallback font: its taller metrics would grow every control past its
		# row. test_pixel_ui checks that the interface text needs none.
	return _pixel_font

static func pixel_size(size: int) -> int:
	return int(round(size * PIXEL_FONT_SCALE))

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
	var outline := edge.darkened(0.3)
	var light := base.lightened(0.22)
	var shadow := base.darkened(0.25)
	var image := Image.create(ART_SIZE, ART_SIZE, false, Image.FORMAT_RGBA8)
	for y in ART_SIZE:
		for x in ART_SIZE:
			var dx := mini(x, ART_SIZE - 1 - x)
			var dy := mini(y, ART_SIZE - 1 - y)
			var color := base
			if dx + dy < 2:
				color = Color.TRANSPARENT
			elif dx == 0 or dy == 0 or dx + dy == 2:
				color = outline
			elif dy == 1:
				color = light if y == 1 else shadow
			elif dx == 1:
				color = light if x == 1 else shadow
			image.set_pixel(x, y, color)
	image.resize(ART_SIZE * ART_PIXEL, ART_SIZE * ART_PIXEL, Image.INTERPOLATE_NEAREST)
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
