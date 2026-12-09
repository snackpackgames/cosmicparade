// The whale's fins as solar sails: a thin, iridescent membrane with darker ribs running out from
// the fin root, faint while folded and glowing as it opens. `unfurl`, 0 to 1, is driven by the
// ship's `unfurl` animation. Two-sided, since a sail is seen from both faces.
// https://github.com/snackpackgames/cosmicparade/issues/288
shader_type spatial;
render_mode cull_disabled, depth_draw_always;

uniform float unfurl : hint_range(0.0, 1.0) = 0.0;
uniform float tessera = 0.03;
uniform float rib_count = 14.0;
uniform float membrane_alpha = 0.72;
uniform float glow = 1.4;

varying vec3 object_pos;


// A thin film's colour, shifting with the angle it is seen at.
vec3 iridescence(float facing) {
	return 0.5 + 0.5 * cos(TAU * (facing * 1.3 + vec3(0.0, 0.33, 0.67)));
}


void vertex() {
	// The fin root is the mesh's origin, so the ribs fan out around it.
	object_pos = VERTEX;
}


void fragment() {
	vec3 p = (floor(object_pos / tessera) + 0.5) * tessera;
	float spread = atan(p.z, p.x);
	float rib = 1.0 - smoothstep(0.0, 0.12, abs(fract(spread * rib_count / PI) - 0.5));
	float facing = abs(dot(NORMAL, VIEW));
	vec3 film = iridescence(facing) * mix(0.45, 1.0, length(p.xz));

	ALBEDO = mix(film * 0.6, vec3(0.08, 0.07, 0.14), rib * 0.7);
	ROUGHNESS = 0.3;
	EMISSION = film * (1.0 - rib * 0.6) * unfurl * glow;
	// Scaled, never assigned: `ALPHA` arrives holding the ship's fade.
	ALPHA *= mix(membrane_alpha, 1.0, rib);
}
