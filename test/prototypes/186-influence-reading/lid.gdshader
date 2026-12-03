// PROTOTYPE (#186). Snapshot of `realm/board/lid_surface.gdshader` with its three includes folded
// in, plus the two lid-side reading rules: A tints and glazes the tesserae, C recolours the hex
// seam. B leaves the lid alone.
shader_type spatial;

#include "res://glaze.gdshaderinc"

uniform float uv_scale;
uniform float relief;
uniform float grout_width;
uniform vec3 seam_color : source_color;
uniform float seam_floor;
uniform float seam_darkening;
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap;
uniform sampler2D normal_texture : filter_linear_mipmap;
uniform sampler2D orm_texture : filter_linear_mipmap;
uniform float hex_inradius;
uniform float seam_rock_occlusion;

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
	float on = step(0.001, influence);
	// C widens the seam on the ceiling so the limit reads as a heavier line.
	float width = grout_width * (layer_on(4) ? 1.0 + ceiling : 1.0);
	float seam = step(hex_inradius - width, reach);

	vec2 uv = world_vertex.xz * uv_scale;
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, -1.0);
	vec3 orm = texture(orm_texture, uv).rgb;
	vec3 albedo = texture(albedo_texture, uv).rgb * orm.r;
	vec3 line = seam_color;
	float line_energy = seam_floor;
	vec3 glow = vec3(0.0);

	if (layer_on(1)) {
		// A: the effect lives on the tesserae. Tint by the authored colour, then a moving glaze
		// that never touches the seam.
		float grey = dot(albedo, vec3(0.3, 0.59, 0.11));
		albedo = mix(albedo, domain_color * grey * 2.2, on * 0.55 * influence);
		float swirl = glaze_swirl(world_vertex.xz);
		glow += domain_color * swirl * influence * 0.32 * on * (1.0 - seam);
		glow += vec3(1.0, 0.85, 0.55) * sparkle(world_vertex.xz) * ceiling * 0.8 * (1.0 - seam);
	}
	if (layer_on(4)) {
		// C: the effect lives in the seam. The tesserae stay bare stone.
		line = mix(seam_color, domain_color, on);
		line = mix(line, vec3(1.0, 0.9, 0.6), ceiling);
		line_energy = mix(seam_floor, 0.6 + 0.25 * influence, on);
	}

	ALBEDO = mix(albedo, albedo * seam_darkening, seam);
	EMISSION = glow + line * seam * line_energy * (1.0 - seam_rock_occlusion * orm.b);
	ROUGHNESS = orm.g;
	vec3 map = texture(normal_texture, uv).rgb * 2.0 - 1.0;
	map.xy *= relief;
	vec3 shaped = normalize(tangent * map.x + binormal * map.y + vec3(0.0, 1.0, 0.0) * map.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(shaped, 0.0)).xyz);
}
