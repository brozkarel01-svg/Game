class_name NestUIArt
extends RefCounted

const TYPEFACE := preload("res://assets/fonts/Nunito.ttf")
const MASCOT := preload("res://assets/generated/pixel_engine_leaf_ant.png")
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

static func typeface(weight: int) -> FontVariation:
	if not _fonts.has(weight):
		var face := FontVariation.new()
		face.base_font = TYPEFACE
		face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = face
	return _fonts[weight]

static func panel(kind: String = "paper") -> StyleBoxFlat:
	if _styles.has(kind):
		return _styles[kind]
	var tones: Array = PALETTE[kind]
	var style := StyleBoxFlat.new()
	style.bg_color = tones[0]
	style.border_color = tones[1]
	if kind != "forest":
		style.set_corner_radius_all(10)
		style.border_width_bottom = 3
		if kind.begins_with("paper"):
			style.set_border_width_all(2)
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
