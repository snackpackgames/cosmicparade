// PROTOTYPE (#186). Biome ground: the ground cover an interior hex wears over its lid
// ([#182](https://github.com/snackpackgames/cosmicparade/issues/182)). Placeholder art: a mosaic
// of small tesserae in the biome's two authored colours, so it reads as laid tile and as
// obviously not the bare stone around it. Its hex seam is kept, so the hex still reads.
shader_type spatial;

#include "res://glaze.gdshaderinc"

uniform float grout_width;
uniform vec3 seam_color : source_color;
uniform float seam_floor;
uniform float seam_darkening;
uniform float hex_inradius;
// How many cover tesserae span one world unit.
uniform float tessera_grid = 10.0;

// The biome's two authored colours. Per instance, like the influence.
instance uniform vec3 cover_a = vec3(0.3, 0.5, 0.3);
instance uniform vec3 cover_b = vec3(0.2, 0.35, 0.2);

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
	float width = grout_width * (layer_on(4) ? 1.0 + ceiling : 1.0);
	float seam = step(hex_inradius - width, reach);

	// Running-bond tesserae: every other row shifted half a tile, as laid mosaic is.
	vec2 g = world_vertex.xz * tessera_grid;
	g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 cell = floor(g);
	vec2 inside = fract(g);
	float grout = 1.0 - step(0.1, inside.x) * step(0.1, inside.y);
	float pick = hash21(cell);
	vec3 colour = pick < 0.6 ? cover_a : cover_b;
	colour *= 0.85 + 0.3 * hash21(cell + 17.0);
	colour = mix(colour, colour * 0.35, grout);

	vec3 line = seam_color;
	float line_energy = seam_floor;
	vec3 glow = vec3(0.0);
	if (layer_on(1)) {
		// A: the effect's glaze runs over the cover too, fainter, so the biome reads as
		// belonging to the same influence as its boundary.
		glow += domain_color * glaze_swirl(world_vertex.xz) * influence * 0.18 * (1.0 - seam);
		glow += vec3(1.0, 0.85, 0.55) * sparkle(world_vertex.xz) * ceiling * 0.8 * (1.0 - seam);
	}
	if (layer_on(4)) {
		line = mix(domain_color, vec3(1.0, 0.9, 0.6), ceiling);
		line_energy = 0.6 + 0.25 * influence;
	}
	ALBEDO = mix(colour, colour * seam_darkening, seam);
	EMISSION = glow + line * seam * line_energy;
	ROUGHNESS = mix(0.55, 0.95, grout);
	// Each tessera tilts a touch, so the cover catches light as laid pieces rather than as a
	// printed sheet.
	vec2 tilt = (vec2(hash21(cell + 3.0), hash21(cell + 9.0)) - 0.5) * 0.25 * (1.0 - grout);
	vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
