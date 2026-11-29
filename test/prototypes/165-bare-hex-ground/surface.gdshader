// SPIKE -- throwaway. A copy of realm/hex_surface.gdshader with three changes, to see
// what a bare hex's top face wants to be:
//
//   1. The lid wears its own maps: sandy loam with rock outcroppings, where the riser
//      keeps the cobble. A riser is the rock cut open; a lid is the rock weathered.
//   2. Moss on the high points of the outcroppings, masked to the rock by orm.b so it
//      never grows on the loam. Driven by a baked crest in orm.g, so nothing here has to
//      know where the sun is -- the version that measured the normal against the sun
//      speckled each chunk's sunward flank and read as paint.
//   3. No emission web on the lid. The only divine light up there is the hex boundary
//      itself, which is the thing that could not be seen before.
shader_type spatial;

// SNAPSHOT EDIT: the game reads these four samplers through two `common/*.gdshaderinc`
// files, so the filter hints are declared in exactly one place. A prototype has no
// `res://common/` to include, so they are folded in here, hints and all.
// The albedo sampler every textured 3D mesh in the project reads through.
//
// It lives in an include rather than in a shader because Godot has no project-wide 3D
// texture filter -- it is BaseMaterial3D.texture_filter, per material -- so the sampler
// hint is what stops the pixel-mosaic look drifting one material at a time. Once more
// than one shader needs that hint, declaring it twice is how the two drift apart; this
// file is the one place it is written.
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap;

// The other three maps the cobble bake produces, for the shaders that light a surface
// rather than only colour it.
//
// Separate from `surface_sampler.gdshaderinc`, which every textured mesh includes: only the
// realm board samples these, and folding them in there would give every furniture material
// three parameters it never reads. Both files exist for the same reason -- Godot has no
// project-wide 3D texture filter, so a filter hint written twice is a hint that will
// eventually disagree with itself, and `test/unit/common/test_surface_shader.gd` fails if a
// consumer declares one of its own.
//
// Two different filters, deliberately. A tessera is a flat authored colour and interpolating
// two of them invents a third that was never in the palette (`adr/0001`), so emission stays
// nearest-filtered like albedo. A surface normal and a roughness are quantities rather than
// colours, and interpolating a quantity is simply correct -- nearest-filtered relief
// staircases instead.
// https://github.com/snackpackgames/cosmicparade/issues/165
uniform sampler2D normal_texture : filter_linear_mipmap;
uniform sampler2D orm_texture : filter_linear_mipmap;
uniform sampler2D emission_texture : source_color, filter_nearest_mipmap;

// The lid's own maps. orm.b carries the rock mask: 1 on an outcropping, 0 on the loam.
uniform sampler2D lid_albedo_texture : source_color, filter_nearest_mipmap;
uniform sampler2D lid_normal_texture : filter_linear_mipmap;
uniform sampler2D lid_orm_texture : filter_linear_mipmap;

uniform vec3 moss_color : source_color;
uniform float moss_roughness;
// Moss takes the tops of the outcroppings, not their flanks: `crest` is how far proud
// of the loam a fragment stands, baked into the lid's orm.g.
uniform float moss_crest_start;
uniform float moss_crest_end;
uniform float rock_roughness;
uniform float loam_roughness;
// The lid's hex boundary carries no web behind it any more, so its floor is its whole
// brightness. The riser keeps the smaller one -- the web is what burns there.
uniform float lid_seam_floor;

uniform float uv_scale;
// The lid tiles over four world units where the riser tiles over two, so the chunk
// layout does not stamp once per hex.
uniform float lid_uv_scale;
uniform float relief;
uniform float hex_inradius;
uniform float hex_circumradius;
uniform float grout_width : hint_range(0.0, 0.3);
uniform float riser_grout_width : hint_range(0.0, 0.3);
uniform vec3 seam_color : source_color;
uniform float seam_energy;
uniform float seam_floor;
uniform float divine_energy;
uniform float seam_darkening;

varying vec3 local_vertex;
varying vec3 local_normal;
varying vec3 world_vertex;
varying float drop;


void vertex() {
	local_vertex = VERTEX;
	local_normal = NORMAL;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	drop = UV2.x;
}


void fragment() {
	vec2 point = local_vertex.xz;
	float reach = max(
			abs(dot(point, vec2(0.866025404, 0.5))),
			max(abs(point.y), abs(dot(point, vec2(0.866025404, -0.5)))));
	float lid = step(hex_inradius - grout_width, reach);

	float corner = step(hex_circumradius - riser_grout_width * 0.5, length(point));
	float lip = step(drop, riser_grout_width);
	float wall = max(corner, lip);

	float top = step(0.5, local_normal.y);
	float seam = mix(wall, lid, top);

	vec2 face = normalize(vec2(local_normal.x, local_normal.z) + vec2(1e-6, 0.0));
	vec2 along = vec2(-face.y, face.x);
	vec2 uv = world_vertex.xz * uv_scale;
	vec2 lid_uv = world_vertex.xz * lid_uv_scale;
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, -1.0);
	if (top < 0.5) {
		uv = vec2(dot(world_vertex.xz, along), -world_vertex.y) * uv_scale;
		tangent = vec3(along.x, 0.0, along.y);
		binormal = vec3(0.0, 1.0, 0.0);
	}

	// Two materials, one surface. The lid is weathered ground, the riser is cut rock.
	vec3 albedo = mix(
			texture(albedo_texture, uv).rgb, texture(lid_albedo_texture, lid_uv).rgb, top);
	vec3 orm = mix(
			texture(orm_texture, uv).rgb, texture(lid_orm_texture, lid_uv).rgb, top);
	vec3 packed_normal = mix(
			texture(normal_texture, uv).rgb,
			texture(lid_normal_texture, lid_uv).rgb, top);
	float rock = orm.b * top;
	float crest = orm.g;

	// The normal first, because the moss is decided against it.
	vec3 map = packed_normal * 2.0 - 1.0;
	map.xy *= relief;
	vec3 shaped = normalize(
			tangent * map.x + binormal * map.y + normalize(local_normal) * map.z);

	// Moss, toward the light. On the rock only -- it grows where there is rock to grow
	// on, and the loam between the outcroppings stays bare.
	// Moss on the high points of the rock. Not against the sun any more: the crest is
	// baked, so this is a texture property and nothing here has to know where the
	// light is.
	float moss = rock * smoothstep(moss_crest_start, moss_crest_end, crest);

	albedo = mix(albedo, moss_color, moss);
	// The lid's own occlusion, which is the contact shadow where the loam meets a
	// chunk. The riser keeps the cobble's treatment, which ignores AO on purpose.
	albedo *= mix(1.0, orm.r, top);
	ALBEDO = mix(albedo, albedo * seam_darkening, seam);
	// The web stays on the risers. A lid carries no light but its own boundary.
	vec3 web = texture(emission_texture, uv).rgb * (1.0 - top);
	EMISSION = web * divine_energy * (1.0 + seam * seam_energy)
			// On a lid the light comes up between the chunks: a boundary crossing bare
			// rock is occluded by it, so the hex line is broken and organic rather
			// than the solid bar a flat floor draws.
			+ seam_color * seam
					* mix(seam_floor, lid_seam_floor * (1.0 - 0.85 * orm.b), top);
	float surface_roughness = mix(
			texture(orm_texture, uv).g, mix(loam_roughness, rock_roughness, orm.b), top);
	ROUGHNESS = mix(surface_roughness, moss_roughness, moss);

	NORMAL = normalize((VIEW_MATRIX * vec4(shaped, 0.0)).xyz);
}
