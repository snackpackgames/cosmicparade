// The galactic wake the Mooring's ship bobs on: soft ripple rings spreading from under the hull and
// a luminous ribbon trailing astern (-Z), in the realm's cyan and violet, laid out in tesserae like
// the board. Unshaded, so `ALBEDO` is the whole of its light: an unshaded shader never reads
// `EMISSION`. Additive, so it only ever brightens what lies under it, and the ship's fade scales it
// through the default `ALPHA`.
// https://github.com/snackpackgames/cosmicparade/issues/288
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

// Where the hull sits on the quad, in the quad's own frame, and the quad's half extents. `Ship`
// overrides `hull` from where `ship.tscn` places `Wake`; this default only matches that scene.
uniform vec2 hull = vec2(0.0, 0.8);
uniform vec2 half_size = vec2(1.2, 1.6);
uniform float energy = 0.9;
uniform float tessera = 0.06;
uniform float ring_speed = 0.3;
uniform float ribbon_speed = 1.5;

const vec3 CYAN = vec3(0.25, 0.85, 1.0);
const vec3 VIOLET = vec3(0.55, 0.3, 1.0);
const int RINGS = 3;

varying vec2 local;


void vertex() {
	local = VERTEX.xz;
}


void fragment() {
	vec2 cell = (floor(local / tessera) + 0.5) * tessera;
	vec2 from_hull = cell - hull;
	float radius = length(from_hull * vec2(1.0, 0.8));

	// Rings born under the hull, widening and fading as they go.
	float rings = 0.0;
	for (int i = 0; i < RINGS; i++) {
		float age = fract(TIME * ring_speed + float(i) / float(RINGS));
		float reach = 0.35 + age * 0.95;
		rings += smoothstep(0.06, 0.0, abs(radius - reach)) * (1.0 - age);
	}

	// The ribbon astern: widening and dimming with distance, rippling as it streams away.
	float astern = max(-from_hull.y, 0.0);
	float sway = 0.05 * sin(astern * 3.0 - TIME * ribbon_speed);
	float width = 0.16 + astern * 0.12;
	float ribbon = smoothstep(width, 0.0, abs(from_hull.x + sway)) * exp(-astern * 0.9)
			* step(-0.2, -from_hull.y);
	float shimmer = 0.6 + 0.4 * sin(astern * 9.0 - TIME * ribbon_speed * 2.0);

	vec2 inside = 1.0 - smoothstep(vec2(0.7), vec2(1.0), abs(local) / half_size);
	vec3 ring_colour = mix(CYAN, VIOLET, clamp(radius / 1.4, 0.0, 1.0));
	vec3 ribbon_colour = mix(CYAN, VIOLET, clamp(astern / 2.0, 0.0, 1.0));
	ALBEDO = (ring_colour * rings * 0.7 + ribbon_colour * ribbon * shimmer)
			* inside.x * inside.y * energy;
}
