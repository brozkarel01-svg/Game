class_name PixelMap
extends RefCounted

# The single map palette, taken from the colours the map already draws with.
const PALETTE: PackedStringArray = [
	# ants, spider and deep shadow
	"141918", "1c1108", "29312e", "3c464b", "626f67", "453525",
	# brood shells, soil and excavated earth
	"573e2c", "715236", "805128", "8f5e2f", "9b6b3a", "a87642", "b78950",
	# straw bedding and dry leaves
	"6f562a", "916d3a", "a7864d",
	"886747", "ac8f68", "c4a071", "f0e0b4", "fff4d0",
	# foliage
	"304225", "426b3c", "4d6634", "667e50", "7e9e55", "86ad53", "b5c767", "72935f", "87a17d",
	# sky, cloud and rain
	"9bb5a2", "adc7d1", "b7c9bb", "dde6df",
	# stone and wood
	"48575e", "5e6c72", "727c80", "95a0a0",
	# sun, food, protein, fruit and warnings
	"ffdf8c", "e9b463", "d28a43", "a8562f", "b3472f", "d1bb7c", "734153", "b66c82", "ba7f6a", "e5bd9c",
]
const LEVELS := 24

static var _lut: ImageTexture

# Oklab with a little extra weight on hue, so warm soils do not turn grey.
static func _lab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var l := pow(0.4122 * c.r + 0.5363 * c.g + 0.0514 * c.b, 1.0 / 3.0)
	var m := pow(0.2119 * c.r + 0.6807 * c.g + 0.1074 * c.b, 1.0 / 3.0)
	var s := pow(0.0883 * c.r + 0.2817 * c.g + 0.6300 * c.b, 1.0 / 3.0)
	return Vector3(0.2105 * l + 0.7936 * m - 0.0041 * s, 1.5 * (1.9780 * l - 2.4286 * m + 0.4506 * s), 1.5 * (0.0259 * l + 0.7828 * m - 0.8087 * s))

# Built once per run: nearest palette colour for every cell of the colour cube.
static func lut() -> ImageTexture:
	if _lut != null:
		return _lut
	var colors: Array[Color] = []
	var labs := PackedVector3Array()
	for hex in PALETTE:
		colors.append(Color(hex))
		labs.append(_lab(colors[-1]))
	var image := Image.create(LEVELS * LEVELS, LEVELS, false, Image.FORMAT_RGB8)
	var top := LEVELS - 1.0
	for b in LEVELS:
		for g in LEVELS:
			for r in LEVELS:
				var wanted := _lab(Color(r / top, g / top, b / top))
				var best := 0
				var best_distance := INF
				for i in labs.size():
					var distance := wanted.distance_squared_to(labs[i])
					if distance < best_distance:
						best = i
						best_distance = distance
				image.set_pixel(b * LEVELS + r, g, colors[best])
	_lut = ImageTexture.create_from_image(image)
	return _lut
