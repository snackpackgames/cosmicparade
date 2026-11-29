// The realm board's surface: the shared surface shader plus grout along every hex's edges.
//
// Nothing else marks a hex boundary. `HexSpace._add_vertex` derives UVs from world position
// on purpose, so the tessera pattern runs across the whole board rather than restarting on
// each hex -- which also means two neighbours at the same height read as one surface. A dark
// band inside each hex's own rim is what real laid mosaic has between tesserae (`adr/0001`).
// https://github.com/snackpackgames/cosmicparade/issues/163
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
uniform vec3 grout_color : source_color;

// `VERTEX` and `NORMAL` are in model space in `vertex()` but view space in `fragment()`, and
// model space is what this needs: each hex is its own mesh centred on its own hex, so a
// vertex's model-space xz is already its offset from the hex centre.
varying vec3 local_vertex;
varying vec3 local_normal;
// How far this fragment falls below its own hex's top face, carried in UV2 by
// `HexSpace._add_vertex`. One material serves the whole board, so the hex's height cannot be
// a uniform and the mesh has to say it.
varying float drop;


void vertex() {
	local_vertex = VERTEX;
	local_normal = NORMAL;
	drop = UV2.x;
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
	ALBEDO = mix(texture(albedo_texture, UV).rgb, grout_color, mix(wall, lid, top));
}
