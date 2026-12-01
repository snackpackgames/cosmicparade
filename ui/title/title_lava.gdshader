shader_type canvas_item;
// Lava-lamp fill for the title's letters.
//
// A Label draws its shadow, outline and fill as separate passes through the
// same material. Only the fill is drawn in pure white (the label's font_color),
// so white marks the fill; the magenta outline and teal shadow pass through.

uniform vec4 liquid_color : source_color = vec4(0.2, 0.12, 0.66, 1.0);
uniform vec4 wax_color : source_color = vec4(0.62, 0.06, 0.34, 1.0);
uniform vec4 core_color : source_color = vec4(0.92, 0.3, 0.56, 1.0);
// One blob per cell; columns of cells drift up or down at their own pace.
uniform float cell_size = 56.0;
// How far a blob's pull reaches. Kept under one cell, so the 3x3 neighbourhood
// sees every blob that can touch a pixel and no seam appears at cell edges.
uniform float blob_reach = 50.0;
// Share of cells left empty, so the liquid shows between blobs.
uniform float empty_share = 0.4;
// Pixels per second.
uniform float drift_speed = 16.0;
uniform float wax_threshold = 0.3;
uniform float edge_softness = 0.04;

varying vec2 local_position;
varying float fill_mask;

vec2 hash2(vec2 cell) {
	vec2 folded = vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)));
	return fract(sin(folded) * 43758.5453);
}

void vertex() {
	local_position = VERTEX;
	fill_mask = step(0.95, min(COLOR.r, min(COLOR.g, COLOR.b)));
}

float lava_field(vec2 position) {
	float column = floor(position.x / cell_size);
	float field = 0.0;
	for (int dx = -1; dx <= 1; dx++) {
		float cell_x = column + float(dx);
		vec2 column_hash = hash2(vec2(cell_x, 7.0));
		float direction = mix(-1.0, 1.0, step(0.5, column_hash.x));
		float scrolled_y = position.y - TIME * drift_speed * (0.5 + column_hash.y) * direction;
		float row = floor(scrolled_y / cell_size);
		for (int dy = -1; dy <= 1; dy++) {
			float cell_y = row + float(dy);
			vec2 jitter = hash2(vec2(cell_x, cell_y));
			vec2 center = (vec2(cell_x, cell_y) + 0.2 + 0.6 * jitter) * cell_size;
			center.x += sin(TIME * 0.7 + jitter.y * 6.2832) * cell_size * 0.15;
			float reach = min(blob_reach * (0.7 + 0.3 * jitter.x), cell_size);
			vec2 offset = vec2(position.x, scrolled_y) - center;
			float falloff = max(0.0, 1.0 - dot(offset, offset) / (reach * reach));
			float present = step(empty_share, fract(jitter.x * 13.7 + jitter.y * 5.3));
			field += falloff * falloff * falloff * present;
		}
	}
	return field;
}

void fragment() {
	float field = lava_field(local_position);
	float wax = smoothstep(wax_threshold - edge_softness, wax_threshold + edge_softness, field);
	float core = smoothstep(wax_threshold + 0.25, 1.0, field);
	vec3 lava = mix(liquid_color.rgb, wax_color.rgb, wax);
	lava = mix(lava, core_color.rgb, core * 0.6);

	vec4 glyph = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(glyph.rgb, lava, fill_mask), glyph.a);
}
