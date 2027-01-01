class_name NestUIArt
extends RefCounted

const TYPEFACE := preload("res://assets/fonts/Nunito.ttf")
const PIXEL_FONT := preload("res://assets/fonts/vt323-latin-400-normal.ttf")
const MASCOT := preload("res://assets/generated/pixel_engine_leaf_ant.png")
const ART_SIZE := 12
const ART_PIXEL := 2
const INK := Color("183c33")
const CREAM := Color("fff8e4")
const FOREST := Color("143c35")
const HONEY := Color("ffce66")
const PALETTE := {
	"paper": [Color("fff4d9"), Color("d7c698")],
	"paper_light": [Color("fffdf2"), Color("ddd1ad")],
	"paper_selected": [Color("e0f3d9"), Color("509469")],
	"forest": [FOREST, FOREST],
	"pine": [Color("24584f"), Color("102f2d")],
	"leaf": [Color("1b7458"), Color("12533e")],
	"hover": [Color("298363"), Color("16583f")],
	"disabled": [Color("d8d9c6"), Color("b4bda7")],
	"honey": [HONEY, Color("da9739")],
	"mint": [Color("e5efdc"), Color("bdcfb2")],
	"clay": [Color("ffe2cb"), Color("dcab8a")],
}
static var _styles: Dictionary = {}
static var _fonts: Dictionary = {}

static func pixel_font() -> Font:
	return PIXEL_FONT

static func pixel_size(size: int) -> int:
	# VT323 draws small at the same point size as the reading font.
	return int(round(size * 1.25))

static func typeface(weight: int) -> FontVariation:
	if not _fonts.has(weight):
		var face := FontVariation.new()
		face.base_font = TYPEFACE
		face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = face
	return _fonts[weight]

static func panel(kind: String = "paper") -> StyleBoxTexture:
	if _styles.has(kind):
		return _styles[kind]
	var tones: Array = PALETTE[kind]
	var base: Color = tones[0]
	var edge: Color = tones[1]
	var art := Image.create(ART_SIZE, ART_SIZE, false, Image.FORMAT_RGBA8)
	art.fill(base)
	if kind != "forest":
		# A stepped corner and bevel are sampled from a small nine-patch.
		var light := base.lightened(0.13)
		var shade := base.darkened(0.18)
		for y in ART_SIZE:
			for x in ART_SIZE:
				var dx := mini(x, ART_SIZE - 1 - x)
				var dy := mini(y, ART_SIZE - 1 - y)
				if dx + dy < 2:
					art.set_pixel(x, y, Color.TRANSPARENT)
				elif dx == 0 or dy == 0 or dx + dy == 2:
					art.set_pixel(x, y, edge)
				elif dy == 1:
					art.set_pixel(x, y, light if y == 1 else shade)
				elif dx == 1:
					art.set_pixel(x, y, light if x == 1 else shade)
	art.resize(ART_SIZE * ART_PIXEL, ART_SIZE * ART_PIXEL, Image.INTERPOLATE_NEAREST)
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(art)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 5
	_styles[kind] = style
	return style

static func accent(button: Button, kind: String) -> void:
	var color := INK if kind in ["honey", "mint", "clay"] else CREAM
	button.add_theme_stylebox_override("normal", panel(kind))
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_focus_color", color)

static func sprite(parent: Node, texture: Texture2D, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.position = rect.position
	image.size = rect.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image
