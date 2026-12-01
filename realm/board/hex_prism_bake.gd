class_name HexPrismBake
extends RefCounted
## Turns `assets/realm/hex_prism_source.tscn`'s CSG trees into the two meshes a hex draws.
##
## Build-time only: `scripts/bake-meshes.sh` runs this and commits the result, and nothing calls
## it while the game is playing. CSG recalculates its mesh whenever it changes, which is why the
## shape is baked once rather than left as CSG on 91 hexes.
##
## It lives in `realm/` rather than `scripts/` because `scripts/` holds bash and not GDScript
## (CLAUDE.md), and a hex's prism is realm geometry.
## https://github.com/snackpackgames/cosmicparade/issues/165

## The lid's share of a baked tree: the one face that points up.
const KEEP_UP := 0
## The riser's share: every face except the caps. Deliberately not "horizontal normals only" --
## see `keeps`.
const KEEP_SIDES := 1

## How far from straight up or down a normal has to be to count as vertical. Flat-shaded CSG
## normals come back exact, so this only has to absorb float error.
const VERTICAL := 0.99


## Whether a face with this normal belongs to `keep`.
##
## `KEEP_SIDES` admits any normal that is not vertical, which is wider than the walls this bake
## actually produces today. That is the point: a bevelled rim or a chamfer is sloped, and a
## filter that kept only horizontal normals would silently delete the first reshape anyone made
## -- which is the entire reason the shape became art. What it does exclude is the degenerate
## case, because `riser_surface.gdshader` builds its frame from
## `normalize(vec2(normal.x, normal.z))`, and that is a divide by zero on a cap and NaN through
## the UV, the tangent and the normal from there on.
static func keeps(normal: Vector3, keep: int) -> bool:
	if keep == KEEP_UP:
		return normal.y > VERTICAL
	return absf(normal.y) < VERTICAL


## One tree's share of its own bake, as a single-surface unindexed `ArrayMesh`, or null when the
## tree has nothing to give.
##
## Null is the important return. CSG defers its mesh update to the end of the frame, so a caller
## that bakes without awaiting one gets an empty result -- and a bake script that wrote that to
## disk would replace the board's geometry with nothing while reporting success. The caller has
## to await a frame first; this refuses rather than trusting that it did.
##
## No material is set. The two faces wear materials built in code from
## `HexCoordinates.CIRCUMRADIUS` (`BoardMaterial`), so a material baked in here would be a
## second copy of a look that is already decided elsewhere.
static func bake(tree: CSGCombiner3D, keep: int) -> ArrayMesh:
	var baked := tree.bake_static_mesh()
	if baked == null or baked.get_surface_count() == 0:
		return null
	var arrays: Array = baked.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if vertices.is_empty():
		return null

	var kept_vertices := PackedVector3Array()
	var kept_normals := PackedVector3Array()
	for triangle in range(0, vertices.size(), 3):
		# The whole triangle or none of it. Flat-shaded faces carry the same normal on all
		# three corners, but they are averaged rather than sampled so a smooth-shaded source
		# fails the threshold honestly instead of depending on which corner was read.
		var face := (normals[triangle] + normals[triangle + 1] + normals[triangle + 2])
		if not keeps(face.normalized(), keep):
			continue
		for corner in 3:
			kept_vertices.append(vertices[triangle + corner])
			kept_normals.append(normals[triangle + corner])
	if kept_vertices.is_empty():
		return null

	var kept: Array = []
	kept.resize(Mesh.ARRAY_MAX)
	kept[Mesh.ARRAY_VERTEX] = kept_vertices
	kept[Mesh.ARRAY_NORMAL] = kept_normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kept)
	return mesh
