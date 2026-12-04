// What the lid and the riser share to show influence: which reading layers are on, the per-hex
// values handed over as instance uniforms, and the animated glaze. Ported from the prototype in
// `test/prototypes/186-influence-reading/`.
// https://github.com/snackpackgames/cosmicparade/issues/186
//
// One shared material per face keeps the board batching; each hex's own values ride along as
// instance uniforms rather than as a material per hex.
// https://github.com/snackpackgames/cosmicparade/issues/184

// Which reading layers are on, as bits: 1 = glaze on the lid, 2 = walls carry the effect's
// colour, 4 = coloured seams. Set on both shared materials at once by `RealmBoard`.
uniform int influence_layers = 7;

bool layer_on(int bit) {
	return (influence_layers & bit) != 0;
}

// The authored colour of the hex's first matched effect.
instance uniform vec3 influence_color = vec3(0.0);
// 0 with no influence; otherwise rises with depth, from 0.55 at depth 0 to 1.0 at the ceiling.
instance uniform float influence_strength = 0.0;
// 1 on a hex at its burgeon ceiling.
instance uniform float at_ceiling = 0.0;

// Snapped to a tessera grid so the glaze moves in whole tiles and never smears across one.
const float GLAZE_GRID = 16.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// A slow swirl of space dust, 0..1. Its period is 60 s / 120 s so the hourly wrap of TIME lands
// on a whole cycle and nothing jumps.
float glaze_swirl(vec2 world_xz) {
	vec2 q = floor(world_xz * GLAZE_GRID) / GLAZE_GRID;
	float t = TIME * 6.2831853 / 60.0;
	float a = sin(q.x * 1.7 + t + 2.0 * sin(q.y * 1.3 - t * 0.5));
	float b = sin(q.y * 2.1 - t * 2.0 + 1.5 * sin(q.x * 0.9 + t));
	return clamp(0.5 + 0.35 * a + 0.25 * b, 0.0, 1.0);
}

// A few tesserae per hex flaring and fading, for the ceiling.
float sparkle(vec2 world_xz) {
	vec2 cell = floor(world_xz * GLAZE_GRID);
	float h = hash21(cell);
	float phase = fract(h * 7.0 + TIME / 4.0);
	return step(0.94, h) * smoothstep(0.0, 0.2, phase) * (1.0 - smoothstep(0.2, 0.6, phase));
}
