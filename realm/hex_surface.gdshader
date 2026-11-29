// The realm board's surface: the baked cobble, plus the jobs a texture cannot do -- the
// divine light along every hex's edges, and a UV that follows the face it is on.
//
// Nothing else marks a hex boundary. `HexSpace._add_vertex` derives UVs from world position
// on purpose, so the tessera pattern runs across the whole board rather than restarting on
// each hex -- which also means two neighbours at the same height read as one surface. A dark
// band inside each hex's own rim is what real laid mosaic has between tesserae (`adr/0001`).
// https://github.com/snackpackgames/cosmicparade/issues/163
//
// The stones themselves come from `assets/realm/cobble.ptex`, baked to four maps by
// `scripts/bake-materials.sh`. What the bake cannot supply is a usable tangent basis: the
// mesh's wall UVs are degenerate, so `SurfaceTool.generate_tangents()` has nothing to work
// from and the basis is rebuilt here per face.
// https://github.com/snackpackgames/cosmicparade/issues/165
//
// Every uniform is set by `BoardMaterial.create_ground()` and none is defaulted here. A
// shader default would be a second copy of a number `HexCoordinates.CIRCUMRADIUS` owns, and
// Godot cannot read a shader default back without a rendering server, so a defaulted uniform
// is neither single-sourced nor testable.
shader_type spatial;

#include "res://common/surface_sampler.gdshaderinc"
#include "res://common/surface_maps.gdshaderinc"

// How many texture tiles one world unit spans, as `HexSpace._add_vertex` applied it to the
// mesh's UVs. The shader needs it to build a riser's UV from world position itself, and it
// is set from `HexSpace.UV_SCALE` so the two cannot disagree.
uniform float uv_scale;
// How hard the baked normal map bends the surface. Relief is most of what makes the board
// read as a pile of stones rather than as a picture of one.
uniform float relief;

// Distance from a hex's centre to the middle of an edge, and to a corner. Both are set from
// CIRCUMRADIUS, never here. The lid's band is measured against the first, a riser's vertical
// corner edges against the second: a point on the hex boundary sits at the inradius halfway
// along an edge and at the circumradius at a corner, so how far out it reaches is what says
// whether it is near a corner.
uniform float hex_inradius;
uniform float hex_circumradius;
// How far in from the rim the band reaches, in world units. The seam between two neighbours
// is twice this, since each hex draws its own half; the board's outer rim is therefore half
// as wide as an interior seam, which is accepted -- telling rim from interior would need
// per-hex data the board does not otherwise carry.
uniform float grout_width : hint_range(0.0, 0.3);
// The risers get their own, wider: a lid is seen nearly face-on from the realm's camera and
// projects at close to its full width, while a riser is seen edge-on and its band compresses
// with the wall, so the lid's number reads as a hairline there.
uniform float riser_grout_width : hint_range(0.0, 0.3);
// The divine power. `emission_texture` is a web of light in every gap the stones leave, and
// a hex boundary is the same web burning harder -- not a second light laid over the rim,
// which read as neon piping rather than as power holding a pile together. The floor term
// keeps a boundary visible where it happens to cross the middle of a stone and the web is
// dark there, and is small for the same reason.
uniform vec3 seam_color : source_color;
uniform float seam_energy;
uniform float seam_floor;
uniform float divine_energy;
// How far the stone under a seam is taken down, so the light in the gap is what the eye
// catches rather than the rock beside it.
uniform float seam_darkening;
// How far in from an exposed edge the lid breaks into loose stones, in world units. Set from
// `BoardMaterial.RIM_BREAK_WIDTH`, which derives it from the margin no furniture prism can
// reach, so the break can never remove ground a placed piece stands on.
uniform float rim_break_width;

// `VERTEX` and `NORMAL` are in model space in `vertex()` but view space in `fragment()`, and
// model space is what this needs: each hex is its own mesh centred on its own hex, so a
// vertex's model-space xz is already its offset from the hex centre.
varying vec3 local_vertex;
varying vec3 local_normal;
// The same point in world space, which is what the texture is sampled against so the pattern
// does not restart per hex. The mesh's own UVs cannot be used on a riser -- see `fragment`.
varying vec3 world_vertex;
// How far this fragment falls below its own hex's top face, carried in UV2 by
// `HexSpace._add_vertex`. One material serves the whole board, so the hex's height cannot be
// a uniform and the mesh has to say it.
varying float drop;
// Whether the edge this fragment's lid triangle belongs to faces nothing, carried in UV2.y by
// `HexSpace._add_vertex`: 1 along an exposed edge, 0 at the hex's centre, and 0 throughout a
// triangle whose edge has a neighbour. The lid's fan is one triangle per edge, so this
// interpolates into its own falloff. The discontinuity at a corner where an exposed edge
// meets an interior one is kept: a rock that ends should end on a definite line.
varying float exposure;


void vertex() {
	local_vertex = VERTEX;
	local_normal = NORMAL;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	drop = UV2.x;
	exposure = UV2.y;
}


void fragment() {
	// `point.y` is the hex's *z* axis, because `point` is the xz of a 3D position. It reads
	// like a mistake and is not one: it is the dot product against the edge axis at 90
	// degrees, written out.
	vec2 point = local_vertex.xz;
	// A flat-top hexagon is the intersection of three slabs, so how far a point reaches
	// toward the boundary is the largest of three dot products -- against the edge axes at
	// 30, 90 and 150 degrees. Opposite edges collapse into the same axis under `abs`. The
	// 0.866025404 here is cos(30), fixed by the hexagon being flat-top; it is not the
	// inradius, which happens to carry the same digits for an unrelated reason.
	float reach = max(
			abs(dot(point, vec2(0.866025404, 0.5))),
			max(abs(point.y), abs(dot(point, vec2(0.866025404, -0.5)))));
	// `step`, not `smoothstep`: a soft band would blur against the nearest-filtered tesserae.
	float lid = step(hex_inradius - grout_width, reach);

	// A riser needs a different question asked of it. `reach` is no use there -- every fragment
	// of a side face sits exactly on the hex boundary, so it equals `hex_inradius` across the
	// whole wall. What bounds a wall instead is its two vertical corner edges and its lip.
	//
	// On the boundary, how far a point reaches from the centre runs from the inradius halfway
	// along an edge up to the circumradius at a corner, and it falls by about half the distance
	// walked away from that corner -- so a threshold half a width in from the circumradius
	// gives a band one width wide along the edge, matching the lid's.
	float corner = step(hex_circumradius - riser_grout_width * 0.5, length(point));
	float lip = step(drop, riser_grout_width);
	float wall = max(corner, lip);

	// Which question to ask. This is the same gate that used to switch grout off entirely on a
	// riser, and it is still load-bearing: `reach` is degenerate on a side face, so asking the
	// lid's question there would swallow the whole wall and speckle it at the equality. The top
	// fan carries straight-up normals and the risers carry horizontal ones, and no triangle
	// mixes the two, so this is 1 or 0 per face and never in between. `test_hex_space.gd` pins
	// that mesh invariant.
	float top = step(0.5, local_normal.y);
	float seam = mix(wall, lid, top);

	// Where the stones are read from, and the frame the normal map is bent against.
	//
	// A lid keeps the mesh's own scheme -- world xz, so the pattern runs across the board --
	// with the texture's two axes lying along world +X and +Z. A riser cannot: the mesh's UV
	// is world xz there too, and the top and bottom of a wall share their xz, so the UV is
	// constant down the whole face and one row of the texture streaks from lip to base. A
	// flat checker hid that; a cobble does not. So a wall builds its own UV from how far
	// along the face the fragment sits and how high it is, and its frame is that same
	// direction and straight down.
	//
	// The 1e-6 keeps `normalize` defined on a lid, whose horizontal normal is zero; the
	// branch discards the result there anyway.
	vec2 face = normalize(vec2(local_normal.x, local_normal.z) + vec2(1e-6, 0.0));
	vec2 along = vec2(-face.y, face.x);
	vec2 uv = world_vertex.xz * uv_scale;
	//
	// Each binormal is the negation of the direction the surface runs as V grows, which is
	// the convention Godot's own tangent generator follows and the one the baked map was
	// written for -- `test_surface_basis.gd` measures that rather than asserting it. Taking
	// the binormal along +V instead mirrors the relief on every face of the board, and a
	// mirrored cobble is still a plausible cobble, so no render would have caught it.
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, -1.0);
	if (top < 0.5) {
		uv = vec2(dot(world_vertex.xz, along), -world_vertex.y) * uv_scale;
		tangent = vec3(along.x, 0.0, along.y);
		binormal = vec3(0.0, 1.0, 0.0);
	}

	vec3 albedo = texture(albedo_texture, uv).rgb;

	// Where the board stops being a board. On an edge that faces nothing, stones go loose
	// and ragged into space rather than ending on a clean cut -- so the lid is eaten away
	// from that edge inward, and `discard` is what does it: thresholding against a value
	// that is constant across a stone drops whole stones and leaves a stone-shaped
	// silhouette, where fading alpha would dissolve the surface evenly and read as fog.
	//
	// That constant-per-stone value is the albedo's own brightness. The palette is six flat
	// authored colours and the mortar between them, so a stone is one brightness all over
	// and the darkest goes first, the mortar before any of them.
	//
	// `exposure` says which edges break and `reach` says how deep, bounded by
	// `rim_break_width` so no hex loses lid a piece could have stood on -- a wing attached
	// by a single edge is exposed on five of six and still keeps its whole placeable top.
	// The lid only: a riser has no bottom face behind it, so a hole in one shows the skybox
	// straight through the board.
	float stone = dot(albedo, vec3(0.299, 0.587, 0.114));
	float erosion = exposure * smoothstep(hex_inradius - rim_break_width, hex_inradius, reach);
	if (top > 0.5 && erosion > stone) {
		discard;
	}

	ALBEDO = mix(albedo, albedo * seam_darkening, seam);
	EMISSION = texture(emission_texture, uv).rgb * divine_energy * (1.0 + seam * seam_energy)
			+ seam_color * seam * seam_floor;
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
