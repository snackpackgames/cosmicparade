// PROTOTYPE (#186). What every face of the prototype shares: which reading rule is showing, the
// per-hex influence handed over as instance uniforms, and the animated glaze.
//
// The instance uniforms are the research note's recommendation
// (`notes/per-hex-biome-and-feature-rendering.md`): one shared material per face, so the board
// still batches, with each hex's own values carried per instance.

// Which reading layers are on, as bits: 1 = A "lid glaze", 2 = B "walls carry it", 4 = C "seam
// lines". The player toggles each independently. Set on every material at once.
uniform int layers = 0;

bool layer_on(int bit) {
	return (layers & bit) != 0;
}

// The authored colour of the hex's influence effect. Never blended (adr/0004): a fused effect
// has its own colour, picked in `main.gd`, not a mix of its domains'.
instance uniform vec3 domain_color = vec3(0.0);
// 0 with no influence; otherwise rises with depth, because depth amplifies an effect
// (adr/0017). 0.55 at depth 0 up to 1.0 at the ceiling.
instance uniform float influence = 0.0;
// 1 on a hex at depth 4: the one authored ceiling effect.
instance uniform float ceiling = 0.0;

// Snapped to a tessera grid so the glaze moves in whole tiles and never smears across one.
// 16 per world unit rather than the bake's 128, which is sub-pixel at the realm camera.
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

// A few tesserae per hex flaring and fading, for the ceiling effect.
float sparkle(vec2 world_xz) {
	vec2 cell = floor(world_xz * GLAZE_GRID);
	float h = hash21(cell);
	float phase = fract(h * 7.0 + TIME / 4.0);
	return step(0.94, h) * smoothstep(0.0, 0.2, phase) * (1.0 - smoothstep(0.2, 0.6, phase));
}
