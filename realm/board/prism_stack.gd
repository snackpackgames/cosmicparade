class_name PrismStack
extends StaticBody3D
## PLACEHOLDER GEOMETRY. A thing's own low prisms, one per hex it occupies, standing on that
## hex's top face. The body sits on the first hex at its ground height and every prism keeps its
## own hex's offset from it. `top_level` makes it draw in board coordinates whatever holds it;
## `collision_layer` is left to the scene that holds it, and `CollisionShape3D`s exist only when
## the stack is drawn solid, so a ghost never takes the cursor's ray.

const PRISM_HEIGHT := 0.5
const PRISM_INSET := 0.7
const ALLOWED_TINT := Color(0.4, 1.0, 0.5, 0.5)
const REFUSED_TINT := Color(1.0, 0.35, 0.35, 0.5)


func _init() -> void:
	top_level = true
	collision_mask = 0


func draw(
	hexes: Array[Vector2i], zones: Array[InfluenceZone], material: Material, solid: bool
) -> void:
	clear()
	if hexes.is_empty():
		return
	var base := HexCoordinates.center_of(hexes[0])
	base.y = Elevation.height_at(hexes[0], zones)
	position = base
	for hex in hexes:
		var offset := HexCoordinates.center_of(hex)
		offset.y = Elevation.height_at(hex, zones)
		offset -= base
		var instance := MeshInstance3D.new()
		instance.mesh = _prism()
		instance.material_override = material
		instance.position = offset
		add_child(instance)
		if solid:
			var shape := CollisionShape3D.new()
			shape.shape = _prism_shape()
			shape.position = offset
			add_child(shape)


## The stack as a ghost: translucent, tinted by whether the pose is allowed, and not solid.
func draw_ghost(hexes: Array[Vector2i], zones: Array[InfluenceZone], allowed: bool) -> void:
	var tint := StandardMaterial3D.new()
	tint.albedo_color = ALLOWED_TINT if allowed else REFUSED_TINT
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw(hexes, zones, tint, false)


## The centre of the first hex's top face, in board coordinates: where something standing on the
## stack sits.
func top() -> Vector3:
	return position + Vector3(0.0, PRISM_HEIGHT, 0.0)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func prism_count() -> int:
	var count := 0
	for child in get_children():
		if child is MeshInstance3D:
			count += 1
	return count


func _corners() -> PackedVector3Array:
	var corners := PackedVector3Array()
	for corner in HexCoordinates.corner_offsets():
		corners.append(corner * PRISM_INSET)
	return corners


func _prism_shape() -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for corner in _corners():
		points.append(corner)
		points.append(corner + Vector3(0.0, PRISM_HEIGHT, 0.0))
	shape.points = points
	return shape


func _prism() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := _corners()
	var rise := Vector3(0.0, PRISM_HEIGHT, 0.0)
	# Clockwise, the same winding the board's baked prism has and for the same reason: Godot culls
	# against it, so each triangle is ordered with its right-hand normal pointing away from the
	# side the face is seen from, opposite to the shading normal. Wound the other way the piece
	# is inside out and reads as a dent in the board.
	# https://github.com/snackpackgames/cosmicparade/issues/161
	for i in 6:
		var next := (i + 1) % 6
		_add(tool, rise, Vector3.UP)
		_add(tool, corners[i] + rise, Vector3.UP)
		_add(tool, corners[next] + rise, Vector3.UP)
		var normal := ((corners[i] + corners[next]) * 0.5).normalized()
		_add(tool, corners[i] + rise, normal)
		_add(tool, corners[next], normal)
		_add(tool, corners[next] + rise, normal)
		_add(tool, corners[i] + rise, normal)
		_add(tool, corners[i], normal)
		_add(tool, corners[next], normal)
	return tool.commit()


func _add(tool: SurfaceTool, vertex: Vector3, normal: Vector3) -> void:
	tool.set_normal(normal)
	tool.set_uv(Vector2(vertex.x, vertex.z))
	tool.add_vertex(vertex)
