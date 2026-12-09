// The ship's nautilus shell: old, finely crafted porcelain. A pale glaze warming toward ivory, a
// fine crackle darker in its cracks, thin teal inlay following the spiral and gold ribs across it.
// Patterned from object space, so the model needs no UVs, and laid out in tesserae like the board.
// https://github.com/snackpackgames/cosmicparade/issues/288
shader_type spatial;

// The spiral's axis, in the model's own frame, and how fast it grows: a nautilus triples its
// radius each turn. Both match `assets/realm/ship/source/ship.blend`.
uniform vec3 spiral_centre = vec3(0.0, 0.70, -0.08);
uniform float growth = 0.1748;
uniform float tessera = 0.022;
uniform vec3 glaze_light : source_color = vec3(0.95, 0.93, 0.87);
uniform vec3 glaze_warm : source_color = vec3(0.86, 0.78, 0.64);
uniform vec3 crack_colour : source_color = vec3(0.46, 0.39, 0.33);
uniform vec3 inlay_teal : source_color = vec3(0.12, 0.52, 0.52);
uniform vec3 inlay_gold : source_color = vec3(0.85, 0.66, 0.28);
uniform float crackle_scale = 8.0;
uniform float ribs = 11.0;

varying vec3 object_pos;


vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)),
			dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}


float value_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash3(cell).x;
	float b = hash3(cell + vec3(1.0, 0.0, 0.0)).x;
	float c = hash3(cell + vec3(0.0, 1.0, 0.0)).x;
	float d = hash3(cell + vec3(1.0, 1.0, 0.0)).x;
	float e = hash3(cell + vec3(0.0, 0.0, 1.0)).x;
	float g = hash3(cell + vec3(1.0, 0.0, 1.0)).x;
	float h = hash3(cell + vec3(0.0, 1.0, 1.0)).x;
	float k = hash3(cell + vec3(1.0, 1.0, 1.0)).x;
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, k, f.x), f.y),
			f.z);
}


// Distance to the nearest Voronoi edge: small along a crack.
float crackle(vec3 p) {
	vec3 cell = floor(p);
	float nearest = 8.0;
	float second = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 site = cell + vec3(float(x), float(y), float(z)) + hash3(cell
						+ vec3(float(x), float(y), float(z)));
				float distance_to = length(p - site);
				if (distance_to < nearest) {
					second = nearest;
					nearest = distance_to;
				} else if (distance_to < second) {
					second = distance_to;
				}
			}
		}
	}
	return second - nearest;
}


void vertex() {
	object_pos = VERTEX;
}


void fragment() {
	vec3 p = (floor(object_pos / tessera) + 0.5) * tessera;
	vec2 around = p.zy - spiral_centre.zy;
	float angle = atan(around.y, around.x);
	float radius = max(length(around), 0.01);
	// Constant along a line that coils with the shell's own growth.
	float along_spiral = log(radius) / growth - angle;

	float age = value_noise(p * 6.0);
	vec3 colour = mix(glaze_light, glaze_warm, smoothstep(0.3, 0.9, age));
	float crack = 1.0 - smoothstep(0.0, 0.09, crackle(p * crackle_scale));
	colour = mix(colour, crack_colour, crack * 0.55);

	float teal_line = 1.0 - smoothstep(0.0, 0.11, abs(fract(along_spiral / (TAU / 3.0)) - 0.5));
	float gold_rib = 1.0 - smoothstep(0.0, 0.07, abs(fract(angle * ribs / TAU) - 0.5));
	colour = mix(colour, inlay_teal, teal_line);
	colour = mix(colour, inlay_gold, gold_rib * (1.0 - teal_line));

	ALBEDO = colour;
	ROUGHNESS = mix(0.22, 0.5, crack);
	METALLIC = gold_rib * (1.0 - teal_line) * 0.7;
	SPECULAR = 0.6;
}
