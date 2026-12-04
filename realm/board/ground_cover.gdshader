// A hex's ground cover: a mosaic of small tesserae in the biome's two authored colours, laid over
// the lid so an interior hex reads as laid tile and as plainly not the bare stone around it. Its
// hex seam is kept, so the hex still reads. Placeholder art; ported from the prototype in
// `test/prototypes/186-influence-reading/`.
// https://github.com/snackpackgames/cosmicparade/issues/186
shader_type spatial;

#include "res://realm/board/influence_glaze.gdshaderinc"

uniform float grout_width;
uniform vec3 seam_color : source_color;
uniform float seam_floor;
uniform float seam_darkening;
uniform float hex_inradius;
// How many cover tesserae span one world unit.
uniform float tessera_grid = 10.0;

// The biome's two authored colours, per instance like the influence.
instance uniform vec3 cover_a : source_color = vec3(0.3, 0.5, 0.3);
instance uniform vec3 cover_b : source_color = vec3(0.2, 0.35, 0.2);

varying vec3 local_vertex;
varying vec3 world_vertex;


void vertex() {
	local_vertex = VERTEX;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	vec2 point = local_vertex.xz;
	float reach = max(
			abs(dot(point, vec2(0.866025404, 0.5))),
			max(abs(point.y), abs(dot(point, vec2(0.866025404, -0.5)))));
	float on = step(0.001, influence_strength);
	float width = grout_width * (layer_on(4) ? 1.0 + at_ceiling : 1.0);
	float seam = step(hex_inradius - width, reach);

	// Running-bond tesserae: every other row shifted half a tile, as laid mosaic is.
	vec2 grid = world_vertex.xz * tessera_grid;
	grid.x += 0.5 * mod(floor(grid.y), 2.0);
	vec2 cell = floor(grid);
	vec2 inside = fract(grid);
	float grout = 1.0 - step(0.1, inside.x) * step(0.1, inside.y);
	vec3 colour = hash21(cell) < 0.6 ? cover_a : cover_b;
	colour *= 0.85 + 0.3 * hash21(cell + 17.0);
	colour = mix(colour, colour * 0.35, grout);

	vec3 line = seam_color;
	float line_energy = seam_floor;
	vec3 glow = vec3(0.0);
	if (layer_on(1)) {
		// The effect's glaze runs over the cover too, fainter, so the biome reads as belonging
		// to the same influence as its boundary.
		glow += influence_color * glaze_swirl(world_vertex.xz) * influence_strength * 0.18 * on
				* (1.0 - seam);
		glow += vec3(1.0, 0.85, 0.55) * sparkle(world_vertex.xz) * at_ceiling * 0.8 * (1.0 - seam);
	}
	if (layer_on(4)) {
		line = mix(seam_color, influence_color, on);
		line = mix(line, vec3(1.0, 0.9, 0.6), at_ceiling);
		line_energy = mix(seam_floor, 0.6 + 0.25 * influence_strength, on);
	}
	ALBEDO = mix(colour, colour * seam_darkening, seam);
	EMISSION = glow + line * seam * line_energy;
	ROUGHNESS = mix(0.55, 0.95, grout);
	// Each tessera tilts a touch, so the cover catches light as laid pieces and not as a print.
	vec2 tilt = (vec2(hash21(cell + 3.0), hash21(cell + 9.0)) - 0.5) * 0.25 * (1.0 - grout);
	vec3 tilted = normalize(vec3(tilt.x, 1.0, tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(tilted, 0.0)).xyz);
}
