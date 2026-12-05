// PROTOTYPE (#222) -- throwaway. One shader for all three parts of a tile: the glazed top, the
// bare clay back, and the clay sides. `style` switches between the three variants. Everything is
// quantised to a pixel grid, like the realm's nearest-filtered surface shader.
shader_type spatial;
render_mode cull_disabled;

uniform int part = 0; // 0 top (glazed front), 1 bottom (clay back), 2 sides
uniform int style = 0; // 0 thick slab, 1 domain rim, 2 tesserae, 3 slab + rim (the mix)
uniform vec3 glaze_colour : source_color = vec3(0.2, 0.3, 0.8);
uniform vec3 clay_colour : source_color = vec3(0.4, 0.25, 0.2);
uniform vec3 clay_colour_b : source_color = vec3(0.3, 0.3, 0.3);
uniform vec3 domain_a : source_color = vec3(1.0);
uniform vec3 domain_b : source_color = vec3(1.0);
uniform bool two_domain = false;
uniform bool lustred = false;
uniform float wash_offset = 0.0;
uniform sampler2D glyph_effect : filter_nearest;
uniform sampler2D glyph_trigger : filter_nearest;
uniform sampler2D glyph_lustre : filter_nearest;
uniform sampler2D backstamp : filter_nearest;

const float PIXELS = 32.0;
const float INRADIUS = 0.4330127;


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


// 0 at the centre, 1 on an edge, for a hex whose corners lie on the x axis.
float hex_distance(vec2 c) {
	c = abs(c);
	return max(c.y, c.x * 0.8660254 + c.y * 0.5) / INRADIUS;
}


float glyph(sampler2D tex, vec2 p, vec2 centre) {
	vec2 g = (p - centre) / (8.0 / PIXELS) + 0.5;
	if (g.x < 0.0 || g.y < 0.0 || g.x > 1.0 || g.y > 1.0) {
		return 0.0;
	}
	return texture(tex, g).r;
}


vec3 ink_for(vec3 colour) {
	float luminance = dot(colour, vec3(0.299, 0.587, 0.114));
	return luminance > 0.42 ? vec3(0.07, 0.06, 0.08) : vec3(0.96, 0.93, 0.84);
}


// How strongly the lustre wash covers this pixel now: a narrow diagonal band that keeps
// sweeping slowly across the face, one after another, so the base reads clean everywhere the
// band isn't. `offset` staggers tiles so a board of them doesn't pulse in step.
const float WASH_PERIOD = 4.0;
const float WASH_SWEEP = 3.4;
float wash(vec2 p, float time, float offset) {
	float t = mod(time + offset, WASH_PERIOD);
	if (t > WASH_SWEEP) {
		return 0.0;
	}
	float front = t / WASH_SWEEP * 1.4 - 0.2;
	float diagonal = (p.x + p.y) * 0.5;
	float strength = 1.0 - smoothstep(0.0, 0.12, abs(diagonal - front));
	return floor(strength * 4.0) / 4.0;
}


vec3 sheen(vec3 colour, vec2 p, float strength) {
	float band = floor((p.x * 1.5 + p.y) * 6.0) / 6.0;
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (band + vec3(0.0, 0.33, 0.67)));
	return mix(colour, mix(rainbow, vec3(1.0, 0.95, 0.8), 0.4), strength * 0.85);
}


void fragment() {
	vec2 cell = floor(UV * PIXELS);
	vec2 p = (cell + 0.5) / PIXELS;
	vec2 c = p - 0.5;
	float n = hash(cell);
	vec3 colour;
	float roughness = 0.85;
	float metallic = 0.0;
	if (part == 0) {
		colour = glaze_colour * (0.92 + 0.16 * n);
		roughness = 0.12;
		float hd = hex_distance(c);
		if (style == 0 || style == 3) {
			// Glaze thins and breaks over the rim, showing the clay beneath.
			colour = mix(colour, clay_colour, smoothstep(0.8, 1.0, hd) * 0.75);
		}
		if (style == 1 || style == 3) {
			if (hd > 0.78) {
				vec3 rim = (two_domain && c.x > 0.0) ? domain_b : domain_a;
				colour = rim * (0.85 + 0.15 * n);
				roughness = 0.6;
			}
		} else if (style == 2) {
			vec2 tessera = floor(UV * 12.0);
			vec2 inside = fract(UV * 12.0);
			float shade = hash(tessera);
			colour = glaze_colour * (0.75 + 0.4 * shade) + vec3(0.04) * (hash(tessera + 3.1) - 0.5);
			if (inside.x < 0.12 || inside.y < 0.12) {
				colour = clay_colour * 0.8;
				roughness = 0.9;
			}
		}
		vec2 effect_at = vec2(11.0, 18.0) / PIXELS;
		vec2 trigger_at = vec2(21.0, 18.0) / PIXELS;
		float badge = step(length(p - trigger_at), 5.5 / PIXELS);
		colour = mix(colour, colour * 0.45, badge * 0.7);
		vec3 ink = ink_for(colour);
		colour = mix(colour, ink, max(glyph(glyph_effect, p, effect_at), glyph(glyph_trigger, p, trigger_at)));
		if (lustred) {
			float strength = wash(p, TIME, wash_offset);
			colour = sheen(colour, p, strength);
			metallic = 0.6 * strength;
			float mark = glyph(glyph_lustre, p, vec2(16.0, 8.0) / PIXELS);
			colour = mix(colour, vec3(1.0, 0.84, 0.35), mark);
		}
	} else if (part == 1) {
		colour = clay_colour * (0.8 + 0.3 * n);
		if (two_domain) {
			float swirl = sin((c.x * 3.0 + c.y * 2.0 + sin(c.y * 9.0) * 0.4) * 9.0);
			colour = mix(colour, clay_colour_b * (0.8 + 0.3 * n), step(0.3, swirl) * 0.8);
		}
		float stamp = glyph(backstamp, p, vec2(16.0, 9.0) / PIXELS);
		colour = mix(colour, colour * 0.45, stamp);
		vec2 effect_at = vec2(11.0, 21.0) / PIXELS;
		vec2 trigger_at = vec2(21.0, 21.0) / PIXELS;
		float badge = step(length(p - trigger_at), 5.5 / PIXELS);
		colour = mix(colour, colour * 0.5, badge * 0.7);
		vec3 ink = ink_for(colour);
		colour = mix(colour, ink, max(glyph(glyph_effect, p, effect_at), glyph(glyph_trigger, p, trigger_at)));
	} else {
		vec2 side_cell = floor(vec2(UV.x * 96.0, UV.y * 8.0));
		colour = clay_colour * (0.8 + 0.3 * hash(side_cell));
		if (style == 0 || style == 3) {
			float drip = 0.4 + 0.18 * sin(UV.x * 6.2831 * 9.0) + 0.08 * sin(UV.x * 6.2831 * 23.0);
			if (floor(UV.y * 8.0) / 8.0 < drip) {
				colour = glaze_colour * (0.85 + 0.15 * hash(side_cell));
				roughness = 0.15;
			}
		} else if (style == 2 && fract(UV.x * 36.0) < 0.12) {
			colour *= 0.7;
		}
	}
	ALBEDO = colour;
	ROUGHNESS = roughness;
	METALLIC = metallic;
}
