// A riser: the face a hex shows where it stands taller than its neighbour, and the rock
// split open to make it. The baked cobble is a tight pavement of laid stones with a web of
// divine light in every gap between them, and a hex boundary is that web burning harder --
// not a second light laid over the rim, which read as neon piping rather than as power
// holding a pile together.
//
// The lid above it is a different material entirely (`realm/board/lid_surface.gdshader`): a wall
// is the rock cut open and a lid is the same rock weathered, and the two share only the hex
// they measure. `HexSpace` carries them as two separate nodes for that reason.
// https://github.com/snackpackgames/cosmicparade/issues/165
//
// The mesh carries no UVs at all: it is baked from `assets/realm/hex_prism_source.tscn` and
// shared by every hex on the board, so a UV baked into it would restart the pattern on each
// hex. This shader builds its own from world position instead -- see `fragment`.
//
// The stones come from `assets/realm/cobble.ptex`, baked to four maps by
// `scripts/bake-materials.sh`. What no bake can supply is a usable tangent basis: the mesh has
// no UVs for one to be derived from, so the basis is rebuilt here per face.
// https://github.com/snackpackgames/cosmicparade/issues/163
shader_type spatial;

#include "res://common/surface_sampler.gdshaderinc"
#include "res://common/surface_maps.gdshaderinc"
#include "res://common/surface_emission.gdshaderinc"
#include "res://realm/board/hex_seam.gdshaderinc"
#include "res://realm/board/influence_glaze.gdshaderinc"

// Distance from a hex's centre to a corner, set from CIRCUMRADIUS and never here. A wall's
// two vertical corner edges are what bound it: on the boundary, how far a point reaches from
// the centre runs from the inradius halfway along an edge up to the circumradius at a corner.
uniform float hex_circumradius;
// The divine power. The floor term in `hex_seam.gdshaderinc` keeps a boundary visible where
// it happens to cross the middle of a stone and the web is dark there, and is small for the
// same reason: here it is added on top of something already bright.
uniform float seam_energy;
uniform float divine_energy;

// `VERTEX` and `NORMAL` are in model space in `vertex()` but view space in `fragment()`, and
// model space is what this needs: each hex is its own mesh centred on its own hex, so a
// vertex's model-space xz is already its offset from the hex centre.
varying vec3 local_vertex;
varying vec3 local_normal;
// The same point in world space, which is what the texture is sampled against so the pattern
// does not restart per hex.
varying vec3 world_vertex;
// How far this fragment falls below its own hex's top face. One material serves the whole
// board, so the hex's height cannot be a uniform -- but it does not need to be in the mesh
// either. `HexSpace` puts the `Riser` node's origin *at* its own top face, so the node's own
// translation is that height, and the drop is the distance from it. The mesh used to carry
// this per vertex in UV2.x, which meant every hex needed its own copy of the geometry.
// https://github.com/snackpackgames/cosmicparade/issues/165
varying float drop;


void vertex() {
	local_vertex = VERTEX;
	local_normal = NORMAL;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Column 3 of the model matrix is the node's world translation, which is this hex's top
	// face. Unaffected by the Y scale that stretches the wall, so the drop stays in world
	// units at every depth.
	drop = MODEL_MATRIX[3].y - world_vertex.y;
}


void fragment() {
	// `point.y` is the hex's *z* axis, because `point` is the xz of a 3D position. It reads
	// like a mistake and is not one: it is the dot product against the edge axis at 90
	// degrees, written out.
	vec2 point = local_vertex.xz;

	// The lid's question -- how far a point reaches toward the boundary -- is no use here.
	// Every fragment of a side face sits exactly on the hex boundary, so that reach equals
	// the inradius across the whole wall. What bounds a wall instead is its two vertical
	// corner edges and its lip.
	//
	// How far a point on the boundary reaches from the centre falls by about half the
	// distance walked away from a corner, so a threshold half a width in from the
	// circumradius gives a band one width wide along the edge, matching the lid's.
	float corner = step(hex_circumradius - grout_width * 0.5, length(point));
	float lip = step(drop, grout_width);
	float seam = max(corner, lip);

	// Where the stones are read from, and the frame the normal map is bent against.
	//
	// The mesh's UV is world xz here too, and the top and bottom of a wall share their xz,
	// so that UV is constant down the whole face and one row of the texture would streak
	// from lip to base. A flat checker hid that; a cobble does not. So a wall builds its own
	// UV from how far along the face the fragment sits and how high it is, and its frame is
	// that same direction and straight down.
	vec2 face = normalize(vec2(local_normal.x, local_normal.z));
	vec2 along = vec2(-face.y, face.x);
	vec2 uv = vec2(dot(world_vertex.xz, along), -world_vertex.y) * uv_scale;
	// The binormal is the negation of the direction the surface runs as V grows, which is the
	// convention Godot's own tangent generator follows and the one the baked map was written
	// for -- `test_surface_basis.gd` measures that rather than asserting it. Taking the
	// binormal along +V instead mirrors the relief on every wall of the board, and a mirrored
	// cobble is still a plausible cobble, so no render would have caught it.
	vec3 tangent = vec3(along.x, 0.0, along.y);
	vec3 binormal = vec3(0.0, 1.0, 0.0);

	vec3 albedo = texture(albedo_texture, uv).rgb;
	vec3 web = texture(emission_texture, uv).rgb;
	vec3 line = seam_color;
	float lip_boost = 1.0;
	if (layer_on(2) && influence_strength > 0.001) {
		// Walls layer: the web keeps its brightness pattern but takes the effect's colour, and
		// burns harder with depth. The ceiling turns the lip band white-gold.
		float web_strength = dot(web, vec3(0.3, 0.59, 0.11)) * 1.6;
		web = influence_color * web_strength * (0.6 + 0.8 * influence_strength);
		line = mix(influence_color, vec3(1.0, 0.9, 0.6), at_ceiling * lip);
		lip_boost = 1.0 + 4.0 * at_ceiling * lip;
	}
	ALBEDO = mix(albedo, albedo * seam_darkening, seam);
	EMISSION = web * divine_energy * (1.0 + seam * seam_energy)
			+ line * seam * seam_floor * lip_boost;
	// Only the roughness channel of the ORM map is read. Its AO would mostly duplicate what
	// the normal map already supplies between the stones, and nothing here is metal.
	ROUGHNESS = texture(orm_texture, uv).g;

	// Normal mapping without mesh tangents, as above: the basis is the face's own, and the
	// result is taken to view space, which is where `NORMAL` lives in `fragment()`.
	vec3 map = texture(normal_texture, uv).rgb * 2.0 - 1.0;
	map.xy *= relief;
	vec3 shaped = normalize(
			tangent * map.x + binormal * map.y + normalize(local_normal) * map.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(shaped, 0.0)).xyz);
}
