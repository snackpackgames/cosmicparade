class_name SlabMesh
extends RefCounted
## A flat-topped prism over a convex ring of corners, from the ground up to `top`, for the parade
## ground's spaces. Wound clockwise as Godot culls (#150): each triangle's right-hand normal points
## away from the side it is seen from. The ring must run in ascending angle round its centre, as
## `HexCoordinates.corner_offsets` and `ParadeLattice.corners_of` do.


static func of(ring: PackedVector3Array, top: float) -> ArrayMesh:
	var middle := Vector3.ZERO
	for corner in ring:
		middle += corner
	middle /= ring.size()
	var rise := Vector3(0.0, top, 0.0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ring.size():
		var corner := ring[i]
		var next := ring[(i + 1) % ring.size()]
		_add(tool, middle + rise, Vector3.UP)
		_add(tool, corner + rise, Vector3.UP)
		_add(tool, next + rise, Vector3.UP)
		var normal := ((corner + next) * 0.5 - middle).normalized()
		_add(tool, corner + rise, normal)
		_add(tool, next, normal)
		_add(tool, next + rise, normal)
		_add(tool, corner + rise, normal)
		_add(tool, corner, normal)
		_add(tool, next, normal)
	return tool.commit()


## The ring pulled toward its centre by `inset` (1 keeps it).
static func inset(ring: PackedVector3Array, factor: float) -> PackedVector3Array:
	var middle := Vector3.ZERO
	for corner in ring:
		middle += corner
	middle /= ring.size()
	var result := PackedVector3Array()
	for corner in ring:
		result.append(middle + (corner - middle) * factor)
	return result


static func _add(tool: SurfaceTool, vertex: Vector3, normal: Vector3) -> void:
	tool.set_normal(normal)
	tool.add_vertex(vertex)
