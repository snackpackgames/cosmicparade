// The Mooring pier's deck: wooden planks, baked from `assets/realm/planks.ptex`, laid along the
// pier. The structure is `lid_surface.gdshader`'s -- the same seam band, glaze and seam layers and
// the same instance uniforms, so `HexSpace.show_influence` means the same thing on a pier -- with
// two differences.
//
// **The boards turn with the pier.** `deck_turn` is set per hex from the pier's rotation, and the
// world-xz UV is turned by it, so the texture's V axis (along which the boards run) lies along the
// pier's stem whichever way it points. The normal map's basis turns with it, or the boards' relief
// would light as if they still ran the old way.
//
// **The hex line shows through the gaps.** Where the stone lid's seam is broken by its rock, the
// deck's is brightest in the gaps between boards (the ORM map's blue channel) and dimmer on wood.
// https://github.com/snackpackgames/cosmicparade/issues/285
shader_type spatial;

#include "res://common/surface_sampler.gdshaderinc"
#include "res://common/surface_maps.gdshaderinc"
#include "res://realm/board/hex_seam.gdshaderinc"
#include "res://realm/board/influence_glaze.gdshaderinc"

uniform float hex_inradius;
// The pier's rotation, in radians: set by `PierSpace.configure_deck`.
instance uniform float deck_turn = 0.0;

varying vec3 local_vertex;
varying vec3 world_vertex;


void vertex() {
	local_vertex = VERTEX;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	// The hex boundary band, exactly as on a stone lid.
	vec2 point = local_vertex.xz;
	float reach = max(
			abs(dot(point, vec2(0.866025404, 0.5))),
			max(abs(point.y), abs(dot(point, vec2(0.866025404, -0.5)))));
	float on = step(0.001, influence_strength);
	float width = grout_width * (layer_on(4) ? 1.0 + at_ceiling : 1.0);
	float seam = step(hex_inradius - width, reach);

	// A counter-clockwise turn of (x, z) by `deck_turn` -- `Vector2.rotated`'s convention -- so
	// the pier's stem lands on +V. The texture's +U and +V then lie along the inverse turn in the
	// world, which is the basis the normal map is read in.
	float c = cos(deck_turn);
	float s = sin(deck_turn);
	vec2 turned = vec2(c * world_vertex.x - s * world_vertex.z, s * world_vertex.x + c * world_vertex.z);
	vec2 uv = turned * uv_scale;
	vec3 tangent = vec3(c, 0.0, -s);
	// Negated +V, the convention `lid_surface.gdshader` documents and `test_surface_basis.gd`
	// measures.
	vec3 binormal = -vec3(s, 0.0, c);

	vec3 orm = texture(orm_texture, uv).rgb;
	vec3 albedo = texture(albedo_texture, uv).rgb * orm.r;
	vec3 line = seam_color;
	float line_energy = seam_floor;
	vec3 glow = vec3(0.0);
	if (layer_on(1)) {
		float grey = dot(albedo, vec3(0.3, 0.59, 0.11));
		albedo = mix(albedo, influence_color * grey * 2.2, on * 0.55 * influence_strength);
		glow += influence_color * glaze_swirl(world_vertex.xz) * influence_strength * 0.32 * on
				* (1.0 - seam);
		glow += vec3(1.0, 0.85, 0.55) * sparkle(world_vertex.xz) * at_ceiling * 0.8 * (1.0 - seam);
	}
	if (layer_on(4)) {
		line = mix(seam_color, influence_color, on);
		line = mix(line, vec3(1.0, 0.9, 0.6), at_ceiling);
		line_energy = mix(seam_floor, 0.6 + 0.25 * influence_strength, on);
	}
	ALBEDO = mix(albedo, albedo * seam_darkening, seam);
	EMISSION = glow + line * seam * line_energy * mix(0.35, 1.0, orm.b);
	ROUGHNESS = orm.g;

	vec3 map = texture(normal_texture, uv).rgb * 2.0 - 1.0;
	map.xy *= relief;
	vec3 shaped = normalize(tangent * map.x + binormal * map.y + vec3(0.0, 1.0, 0.0) * map.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(shaped, 0.0)).xyz);
}
