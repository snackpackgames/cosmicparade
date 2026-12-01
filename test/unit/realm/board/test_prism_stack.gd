extends GutTest
## The placeholder prisms a thing draws of itself.


func _stack() -> PrismStack:
	return add_child_autofree(PrismStack.new())


func _draw(stack: PrismStack, solid: bool, zones: Array[InfluenceZone] = []) -> void:
	stack.draw(
		[Vector2i.ZERO] as Array[Vector2i], zones, BoardMaterial.create(), solid
	)


func _count_of(stack: PrismStack, type: Variant) -> int:
	var count := 0
	for child in stack.get_children():
		if is_instance_of(child, type):
			count += 1
	return count


func test_a_body_rides_the_height_of_the_ground_under_it() -> void:
	var stack := _stack()
	var zones: Array[InfluenceZone] = [
		InfluenceZone.new(Domain.Kind.STONE, [Vector2i.ZERO] as Array[Vector2i]),
		InfluenceZone.new(Domain.Kind.STONE, [Vector2i.ZERO] as Array[Vector2i]),
	]
	_draw(stack, true, zones)
	assert_almost_eq(stack.position.y, Elevation.height_for_depth(1), 0.0001)


func _assert_wound_outward(mesh: ArrayMesh) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	assert_null(arrays[Mesh.ARRAY_INDEX], "unindexed, so vertices are read three at a time")
	assert_eq(vertices.size(), 54, "six triangles of top face and twelve of wall")
	for triangle in range(0, vertices.size(), 3):
		var right_hand := (
			(vertices[triangle + 1] - vertices[triangle])
			. cross(vertices[triangle + 2] - vertices[triangle])
			. normalized()
		)
		assert_lt(
			right_hand.dot(normals[triangle]),
			0.0,
			"triangle %d is wound inside out" % [triangle / 3]
		)


func _mesh_instance_of(stack: PrismStack) -> MeshInstance3D:
	for child in stack.get_children():
		if child is MeshInstance3D:
			return child
	return null


# Godot's front faces are clockwise, so a visible triangle's right-hand normal points AWAY from
# the side it is seen from, opposite its shading normal. Wound the other way every face is
# culled and a placed piece reads as a dent scooped out of the board.
# https://github.com/snackpackgames/cosmicparade/issues/150
# https://github.com/snackpackgames/cosmicparade/issues/161
func test_every_face_of_a_placed_piece_is_wound_so_it_is_not_culled() -> void:
	var stack := _stack()
	_draw(stack, true)
	_assert_wound_outward(_mesh_instance_of(stack).mesh as ArrayMesh)


## A prism is a hex too, but inset by `PrismStack.PRISM_INSET`, so the board's inradius
## would band the middle of a prism's face instead of its rim. Furniture keeps the plain
## surface until someone decides what a multi-hex piece's internal seams should look like.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_a_placed_piece_is_not_grouted_at_the_board_hex_radius() -> void:
	var stack := _stack()
	_draw(stack, true)
	var material := _mesh_instance_of(stack).material_override as ShaderMaterial
	assert_eq(material.shader, load("res://common/surface.gdshader"))


func test_a_stack_drawn_not_solid_has_no_collision_shape() -> void:
	var stack := _stack()
	_draw(stack, false)
	assert_eq(_count_of(stack, MeshInstance3D), 1)
	assert_eq(_count_of(stack, CollisionShape3D), 0)
	_draw(stack, true)
	await wait_frames(1)
	assert_eq(_count_of(stack, CollisionShape3D), 1)


func test_drawing_again_replaces_the_previous_prisms() -> void:
	var stack := _stack()
	_draw(stack, true)
	stack.draw(
		[Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i],
		[] as Array[InfluenceZone],
		BoardMaterial.create(),
		true
	)
	await wait_frames(1)
	assert_eq(stack.prism_count(), 2)
	assert_eq(stack.get_child_count(), 4, "two prisms and two shapes, none left over")


func test_clearing_draws_nothing() -> void:
	var stack := _stack()
	_draw(stack, true)
	stack.clear()
	await wait_frames(1)
	assert_eq(stack.prism_count(), 0)
	assert_eq(stack.get_child_count(), 0)


func test_it_draws_in_board_coordinates_whatever_its_parent() -> void:
	var stack: PrismStack = autofree(PrismStack.new())
	assert_true(stack.top_level)
	assert_eq(stack.collision_mask, 0)
