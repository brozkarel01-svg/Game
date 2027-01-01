shader_type canvas_item;
render_mode unshaded;

// Redraws the finished map on a grid of one logical unit in a limited palette.
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
// 24x24x24 colour cube, laid out as 576x24 (x = blue * 24 + red, y = green).
uniform sampler2D palette_lut : filter_nearest;
uniform vec2 grid_phase;
uniform vec2 map_size;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float brightness(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 per_unit = vec2(dFdx(SCREEN_UV.x) / dFdx(local.x), dFdy(SCREEN_UV.y) / dFdy(local.y));
	vec2 cell = floor(local - grid_phase) + grid_phase + 0.5;
	vec2 base = SCREEN_UV - local * per_unit;
	vec2 limit = map_size - 0.25;
	// Slightly off-centre, so no tap lands exactly between two screen pixels.
	vec3 colour = textureLod(screen_texture, base + clamp(cell + 0.03, vec2(0.25), limit) * per_unit, 0.0).rgb;
	// Ant legs are thinner than a cell: a near-black tap wins over the centre.
	vec3 darkest = colour;
	for (int i = 0; i < 4; i++) {
		vec2 tap = vec2(float(i % 2), float(i / 2)) * 0.5 - 0.23;
		vec3 other = textureLod(screen_texture, base + clamp(cell + tap, vec2(0.25), limit) * per_unit, 0.0).rgb;
		if (brightness(other) < brightness(darkest)) {
			darkest = other;
		}
	}
	// Only where the centre is ground or sky, so an ant keeps its highlights.
	bool background = colour.r - colour.b > 0.15 || brightness(colour) > 0.45;
	if (brightness(darkest) < 0.22 && background) {
		colour = darkest;
	}
	ivec3 step_ = ivec3(colour * 23.0 + 0.5);
	COLOR = vec4(texelFetch(palette_lut, ivec2(step_.b * 24 + step_.r, step_.g), 0).rgb, 1.0);
}
