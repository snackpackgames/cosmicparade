// A cosmic puddle at the foot of each of the Mooring pier's posts: a small, flat pool of drifting
// nebula, violet into cyan into magenta, with a few glints twinkling in it and a brighter ring
// where the post stands in it. Added light rather than a surface, so it glows against the void
// under the realm and never darkens what is behind it. Animated by `TIME`; casts no shadow.
// https://github.com/snackpackgames/cosmicparade/issues/285
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

// Where the post meets the pool, as a share of the puddle's radius.
uniform float ring_radius = 0.36;
uniform float energy = 1.6;

const vec3 VIOLET = vec3(0.35, 0.1, 0.6);
const vec3 CYAN = vec3(0.2, 0.8, 1.0);
const vec3 MAGENTA = vec3(0.9, 0.3, 0.8);


float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}


float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x),
			f.y);
}


void fragment() {
	// -1..1 across the disc, so 1.0 is its rim.
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = 1.0 - smoothstep(0.55, 1.0, r);
	if (edge <= 0.0) {
		discard;
	}
	// Each puddle drifts on its own: its world position seeds the field.
	vec2 seed = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz * 3.1;
	float slow = noise(p * 2.2 + seed + vec2(TIME * 0.13, -TIME * 0.09));
	float fast = noise(p * 5.0 - seed + vec2(-TIME * 0.21, TIME * 0.17));
	float field = 0.6 * slow + 0.4 * fast;
	vec3 colour = mix(VIOLET, CYAN, smoothstep(0.25, 0.65, field));
	colour = mix(colour, MAGENTA, smoothstep(0.6, 0.9, fast) * 0.7);
	// Sparse glints: a cell lights when its draw is high, pulsing on its own clock.
	vec2 star_cell = floor(p * 9.0 + seed);
	float star = step(0.93, hash(star_cell))
			* (0.5 + 0.5 * sin(TIME * (2.0 + 4.0 * hash(star_cell + 7.0)) + hash(star_cell) * 6.283))
			* (1.0 - smoothstep(0.0, 0.18, length(fract(p * 9.0 + seed) - 0.5)));
	float ring = exp(-pow((r - ring_radius) * 14.0, 2.0));
	// Unshaded, so `ALBEDO` is the whole of the light: an unshaded shader never reads `EMISSION`.
	ALBEDO = (colour * (0.35 + 0.65 * field) + vec3(1.0) * star + CYAN * ring * 0.8)
			* edge * energy;
}
