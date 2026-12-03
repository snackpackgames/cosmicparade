// PROTOTYPE (#186). Snapshot of `realm/board/riser_surface.gdshader` with its four includes folded
// in, plus rule B: the divine web in the cobble burns in the effect's authored colour, so a raised
// stack says what it is from the side. A and C leave the riser alone.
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
uniform sampler2D emission_texture : source_color, filter_nearest_mipmap;
uniform float hex_circumradius;
uniform float seam_energy;
uniform float divine_energy;

varying vec3 local_vertex;
varying vec3 local_normal;
varying vec3 world_vertex;
varying float drop;


void vertex() {
	local_vertex = VERTEX;
	local_normal = NORMAL;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	drop = MODEL_MATRIX[3].y - world_vertex.y;
}


void fragment() {
	vec2 point = local_vertex.xz;
	float corner = step(hex_circumradius - grout_width * 0.5, length(point));
	float lip = step(drop, grout_width);
	float seam = max(corner, lip);

	vec2 face = normalize(vec2(local_normal.x, local_normal.z));
	vec2 along = vec2(-face.y, face.x);
	vec2 uv = vec2(dot(world_vertex.xz, along), -world_vertex.y) * uv_scale;
	vec3 tangent = vec3(along.x, 0.0, along.y);
	vec3 binormal = vec3(0.0, 1.0, 0.0);

	vec3 albedo = texture(albedo_texture, uv).rgb;
	vec3 web = texture(emission_texture, uv).rgb;
	vec3 line = seam_color;
	if (layer_on(2) && influence > 0.001) {
		// B: the web keeps its brightness pattern but takes the effect's colour, and burns
		// harder with depth. The ceiling turns the lip band white-gold.
		float strength = dot(web, vec3(0.3, 0.59, 0.11)) * 1.6;
		web = domain_color * strength * (0.6 + 0.8 * influence);
		line = mix(domain_color, vec3(1.0, 0.9, 0.6), ceiling * lip);
	}
	ALBEDO = mix(albedo, albedo * seam_darkening, seam);
	float lip_boost = layer_on(2) ? 1.0 + 4.0 * ceiling * lip : 1.0;
	EMISSION = web * divine_energy * (1.0 + seam * seam_energy)
			+ line * seam * seam_floor * lip_boost;
	ROUGHNESS = texture(orm_texture, uv).g;
	vec3 map = texture(normal_texture, uv).rgb * 2.0 - 1.0;
	map.xy *= relief;
	vec3 shaped = normalize(
			tangent * map.x + binormal * map.y + normalize(local_normal) * map.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(shaped, 0.0)).xyz);
}
