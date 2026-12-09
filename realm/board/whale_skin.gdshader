// The old whale's skin: deep navy to slate, mottled with age, paler underneath, with a scatter of
// small cyan lights that pulse slowly, as a creature from the deep would carry. Patterned from
// object space, so the model needs no UVs, and laid out in tesserae like the board.
// https://github.com/snackpackgames/cosmicparade/issues/288
shader_type spatial;

uniform float tessera = 0.022;
uniform vec3 navy : source_color = vec3(0.06, 0.09, 0.18);
uniform vec3 slate : source_color = vec3(0.2, 0.25, 0.32);
uniform vec3 belly : source_color = vec3(0.42, 0.47, 0.52);
// The height of the head's waterline in the model's frame: below it the skin pales.
uniform float belly_line = 0.2;
uniform vec3 light_colour : source_color = vec3(0.35, 0.9, 1.0);
uniform float light_cell = 0.07;
uniform float light_share = 0.1;
uniform float light_energy = 2.2;
uniform float pulse_speed = 0.8;

varying vec3 object_pos;


float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}


float value_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(cell), hash(cell + vec3(1, 0, 0)), f.x),
			mix(hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), f.x),
			mix(hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)), f.x), f.y), f.z);
}


void vertex() {
	object_pos = VERTEX;
}


void fragment() {
	vec3 p = (floor(object_pos / tessera) + 0.5) * tessera;
	float mottle = value_noise(p * 9.0) * 0.6 + value_noise(p * 23.0) * 0.4;
	vec3 colour = mix(navy, slate, smoothstep(0.35, 0.75, mottle));
	colour = mix(colour, belly, smoothstep(belly_line + 0.04, belly_line - 0.08, p.y) * 0.8);

	vec3 light_cell_id = floor(object_pos / light_cell);
	float chosen = step(1.0 - light_share, hash(light_cell_id));
	vec3 light_centre = (light_cell_id + 0.5) * light_cell;
	float spot = chosen * step(length(p - light_centre), light_cell * 0.3);
	float pulse = 0.55 + 0.45 * sin(TIME * pulse_speed + hash(light_cell_id + 7.0) * TAU);

	ALBEDO = colour;
	ROUGHNESS = 0.55;
	EMISSION = light_colour * spot * pulse * light_energy;
}
