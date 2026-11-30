extends GutTest
## A single hex space: a prism from its own top face down to the board base.

const SCENE := preload("res://realm/hex_space.tscn")


## Surface 0 is the lid's fan and surface 1 the walls. Tests say which they mean.
func _arrays(space: HexSpace, surface: int) -> Array:
	return space.get_node("MeshInstance3D").mesh.surface_get_arrays(surface)


func _space(hex: Vector2i, depth: int) -> HexSpace:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(hex, BoardMaterial.create_lid(), BoardMaterial.create_riser())
	space.set_depth(depth)
	return space


# The scene carries the structure, so the two nodes and the layer exist before anything
# configures the space. https://github.com/snackpackgames/cosmicparade/issues/148
func test_the_scene_brings_its_own_body_and_mesh() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	assert_not_null(space.get_node_or_null("MeshInstance3D"), "the mesh is authored, not built")
	assert_not_null(space.get_node_or_null("CollisionShape3D"), "and so is the shape's node")
	assert_eq(space.collision_layer, 1, "realm_space is bit 1, set in the inspector")
	assert_eq(space.collision_mask, 0, "the board detects nothing")


# The editor preview generates a mesh, a shape and two materials onto nodes the scene owns, so
# all of it is dropped before a save writes the file and rebuilt after. Authored geometry
# could drift from the height the runtime derives (`adr/0014`), so none of it may land on disk.
# A missed material is a material written into `hex_space.tscn`.
# https://github.com/snackpackgames/cosmicparade/issues/148
func test_neither_material_survives_into_a_saved_scene() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var instance: MeshInstance3D = space.get_node("MeshInstance3D")
	space._clear_generated_state()
	assert_null(instance.mesh, "no mesh is written")
	assert_null(instance.get_surface_override_material(0), "nor the lid's material")
	assert_null(instance.get_surface_override_material(1), "nor the riser's")
	assert_null(space.get_node("CollisionShape3D").shape, "nor the collision prism")


func test_the_geometry_and_both_materials_come_back_after_the_save() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var instance: MeshInstance3D = space.get_node("MeshInstance3D")
	var lid: Material = instance.get_surface_override_material(0)
	var riser: Material = instance.get_surface_override_material(1)
	space._clear_generated_state()
	space._restore_generated_state()
	assert_not_null(instance.mesh, "the mesh is rebuilt")
	assert_eq(instance.get_surface_override_material(0), lid, "the same lid comes back")
	assert_eq(instance.get_surface_override_material(1), riser, "and the same riser")
	assert_almost_eq(space.top_height(), Elevation.height_for_depth(2), 0.0001, "same depth")


## `material_override` covers a whole mesh, so the two faces are dressed per surface instead.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_each_surface_wears_the_material_for_the_face_it_is() -> void:
	var instance: MeshInstance3D = _space(Vector2i.ZERO, 2).get_node("MeshInstance3D")
	assert_null(instance.material_override, "an override would cover both surfaces")
	var lid: ShaderMaterial = instance.get_surface_override_material(0)
	var riser: ShaderMaterial = instance.get_surface_override_material(1)
	assert_eq(lid.shader, load("res://realm/lid_surface.gdshader"))
	assert_eq(riser.shader, load("res://realm/riser_surface.gdshader"))


func test_it_is_a_passive_target_on_realm_space() -> void:
	var space := _space(Vector2i.ZERO, 0)
	assert_eq(space.collision_layer, 1, "realm_space is bit 1")
	assert_eq(space.collision_mask, 0, "the board detects nothing")


func test_it_sits_at_its_hex_centre() -> void:
	var space := _space(Vector2i(2, -1), 0)
	assert_eq(space.position, HexCoordinates.center_of(Vector2i(2, -1)))


# Every hex has a body regardless of depth: a flat hex is a zero-rise column.
# https://github.com/snackpackgames/cosmicparade/issues/39
func test_a_flat_hex_still_has_a_body_with_a_top_face_at_board_level() -> void:
	var space := _space(Vector2i.ZERO, 0)
	assert_almost_eq(space.top_height(), 0.0, 0.0001)
	assert_eq(space.get_shape_owners().size(), 1)


func test_its_top_face_rises_with_its_depth() -> void:
	assert_almost_eq(_space(Vector2i.ZERO, 3).top_height(), Elevation.height_for_depth(3), 0.0001)


func test_the_collision_prism_spans_the_top_face_to_the_board_base() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var shape: ConvexPolygonShape3D = space.get_node("CollisionShape3D").shape
	assert_eq(shape.points.size(), 12, "six top corners and six base corners")
	var heights: Array[float] = []
	for point: Vector3 in shape.points:
		if not heights.has(point.y):
			heights.append(point.y)
	heights.sort()
	assert_eq(heights.size(), 2)
	assert_almost_eq(heights[0], HexSpace.BASE_Y, 0.0001)
	assert_almost_eq(heights[1], Elevation.height_for_depth(2), 0.0001)


# Godot's front faces are clockwise: a visible triangle's right-hand normal points AWAY from
# the side it is seen from, opposite to its shading normal. `CylinderMesh` with six radial
# segments -- the same shape, authored by Godot -- winds all 36 of its faces that way. Wound the
# other way every face of the prism is culled and a hex reads as a shell with its lid missing,
# which is what it did. Heights and the collision prism are unaffected by winding, so no other
# test here can see this. https://github.com/snackpackgames/cosmicparade/issues/150
func test_every_face_is_wound_so_it_is_not_culled() -> void:
	var space := _space(Vector2i(2, -1), 3)
	for surface in 2:
		var arrays: Array = _arrays(space, surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		assert_null(arrays[Mesh.ARRAY_INDEX], "unindexed, so vertices are read three at a time")
		for triangle in range(0, vertices.size(), 3):
			var right_hand := (
				(vertices[triangle + 1] - vertices[triangle])
				. cross(vertices[triangle + 2] - vertices[triangle])
				. normalized()
			)
			assert_lt(
				right_hand.dot(normals[triangle]),
				0.0,
				"surface %d triangle %d is wound inside out" % [surface, triangle / 3]
			)


func test_the_top_face_is_level_so_the_riser_is_vertical() -> void:
	# Discrete risers, never smoothed slopes: every top corner is at the hex's
	# own height. https://github.com/snackpackgames/cosmicparade/issues/28
	var space := _space(Vector2i.ZERO, 1)
	var top := Elevation.height_for_depth(1)
	for surface in 2:
		for vertex: Vector3 in _arrays(space, surface)[Mesh.ARRAY_VERTEX]:
			assert_true(
				is_equal_approx(vertex.y, top) or is_equal_approx(vertex.y, HexSpace.BASE_Y),
				"a vertex at y=%f is neither the top face nor the base" % vertex.y
			)


func test_changing_depth_replaces_the_geometry_rather_than_adding_to_it() -> void:
	var space := _space(Vector2i.ZERO, 1)
	var before: int = space.get_child_count()
	space.set_depth(4)
	assert_eq(space.get_child_count(), before)
	assert_almost_eq(space.top_height(), Elevation.height_for_depth(4), 0.0001)


## Each face's shader is written for the face it dresses -- the lid measures a band against
## the inradius, which is degenerate on a wall -- so the split has to be clean: every lid
## vertex straight up and on the top face, every wall vertex horizontal.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_the_lid_surface_holds_the_top_face_and_nothing_else() -> void:
	var space := _space(Vector2i(1, -2), 2)
	var lid: Array = _arrays(space, 0)
	var vertices: PackedVector3Array = lid[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = lid[Mesh.ARRAY_NORMAL]
	var top := Elevation.height_for_depth(2)
	for i in vertices.size():
		# Not an exact `Vector3.UP` comparison: `ArrayMesh` stores normals compressed, so a
		# vertex authored as straight up reads back about 1.5e-5 off it.
		assert_almost_eq(normals[i].y, 1.0, 0.001, "vertex %d: a lid normal must point up" % i)
		assert_lt(
			Vector2(normals[i].x, normals[i].z).length(),
			0.001,
			"vertex %d: a lid normal must not lean" % i
		)
		assert_almost_eq(
			vertices[i].y, top, 0.0001, "vertex %d is on the lid but not on the top face" % i
		)
	for i in (_arrays(space, 1)[Mesh.ARRAY_NORMAL] as PackedVector3Array).size():
		var normal: Vector3 = _arrays(space, 1)[Mesh.ARRAY_NORMAL][i]
		assert_almost_eq(normal.y, 0.0, 0.0001, "vertex %d: a wall normal is horizontal" % i)


## The shader reads only `xz`, so a hex has to keep its footprint as it rises or a raised hex
## would lose its grout. https://github.com/snackpackgames/cosmicparade/issues/163
func test_raising_a_hex_does_not_move_its_top_face_sideways() -> void:
	var flat := _space(Vector2i.ZERO, 0)
	var raised := _space(Vector2i.ZERO, 4)
	for surface in 2:
		var flat_vertices: PackedVector3Array = _arrays(flat, surface)[Mesh.ARRAY_VERTEX]
		var raised_vertices: PackedVector3Array = _arrays(raised, surface)[Mesh.ARRAY_VERTEX]
		for i in flat_vertices.size():
			assert_almost_eq(raised_vertices[i].x, flat_vertices[i].x, 0.0001)
			assert_almost_eq(raised_vertices[i].z, flat_vertices[i].z, 0.0001)


## The risers carry their own grout, and the shader cannot know how tall this hex stands: one
## material serves the whole board, so the top height cannot be a uniform. UV2 carries how far
## each vertex sits below its own hex's top face instead, which is what lets the band find the
## lip of a wall. https://github.com/snackpackgames/cosmicparade/issues/163
func test_uv2_carries_how_far_each_vertex_falls_below_the_top_face() -> void:
	var space := _space(Vector2i(-1, 2), 3)
	var top := Elevation.height_for_depth(3)
	for surface in 2:
		var arrays: Array = _arrays(space, surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var drops: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		assert_eq(drops.size(), vertices.size(), "every vertex needs its own drop")
		for i in vertices.size():
			assert_almost_eq(
				drops[i].x, top - vertices[i].y, 0.0001, "vertex %d carries the wrong drop" % i
			)


func test_the_top_face_falls_no_distance_at_all_below_itself() -> void:
	var drops: PackedVector2Array = _arrays(_space(Vector2i.ZERO, 2), 0)[Mesh.ARRAY_TEX_UV2]
	for i in drops.size():
		assert_almost_eq(drops[i].x, 0.0, 0.0001, "lid vertex %d should not fall" % i)


## UV2 carries one number now. Its second channel was #165's exposure -- which of a hex's six
## edges faced nothing -- and the rim break it fed is gone, so nothing reads it.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_uv2_second_channel_carries_nothing() -> void:
	var space := _space(Vector2i(-1, 2), 3)
	for surface in 2:
		for pair: Vector2 in _arrays(space, surface)[Mesh.ARRAY_TEX_UV2]:
			assert_almost_eq(pair.y, 0.0, 0.0001)


## Two surfaces, so the lid and the walls can wear different materials. Surface 0 is the lid:
## the shader that dresses it is the one a biome will replace.
func test_the_lid_is_surface_zero_and_the_walls_are_surface_one() -> void:
	var space := _space(Vector2i(1, -2), 2)
	var mesh: ArrayMesh = space.get_node("MeshInstance3D").mesh
	assert_eq(mesh.get_surface_count(), 2)
	assert_eq(
		(_arrays(space, 0)[Mesh.ARRAY_NORMAL] as PackedVector3Array).size(),
		18,
		"six triangles from the centre"
	)
	assert_eq(
		(_arrays(space, 1)[Mesh.ARRAY_NORMAL] as PackedVector3Array).size(),
		36,
		"two triangles per edge"
	)


## A flat board still has walls: every hex drops to `BASE_Y` whatever its depth, so surface 1
## is never empty and the riser's material is never dressing nothing.
func test_a_hex_at_depth_zero_still_has_a_wall_surface() -> void:
	var space := _space(Vector2i.ZERO, 0)
	assert_eq(space.get_node("MeshInstance3D").mesh.get_surface_count(), 2)
	assert_eq((_arrays(space, 1)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 36)
