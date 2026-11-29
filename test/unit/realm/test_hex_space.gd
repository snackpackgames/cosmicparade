extends GutTest
## A single hex space: a prism from its own top face down to the board base.

const SCENE := preload("res://realm/hex_space.tscn")


func _space(hex: Vector2i, depth: int) -> HexSpace:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(hex, BoardMaterial.create())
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


# The editor preview generates a mesh, a shape and a material onto nodes the scene owns, so
# all three are dropped before a save writes the file and rebuilt after. Authored geometry
# could drift from the height the runtime derives (`adr/0014`), so none of it may land on disk.
# https://github.com/snackpackgames/cosmicparade/issues/148
func test_nothing_it_generates_survives_into_a_saved_scene() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var mesh_instance: MeshInstance3D = space.get_node("MeshInstance3D")
	space._clear_generated_state()
	assert_null(mesh_instance.mesh, "no mesh is written")
	assert_null(mesh_instance.material_override, "no material either")
	assert_null(space.get_node("CollisionShape3D").shape, "nor the collision prism")


func test_the_geometry_comes_back_at_the_depth_it_had_before_the_save() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var mesh_instance: MeshInstance3D = space.get_node("MeshInstance3D")
	var material: Material = mesh_instance.material_override
	space._clear_generated_state()
	space._restore_generated_state()
	assert_not_null(mesh_instance.mesh, "the mesh is rebuilt")
	assert_eq(mesh_instance.material_override, material, "the same material comes back")
	assert_almost_eq(space.top_height(), Elevation.height_for_depth(2), 0.0001, "same depth")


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
	var mesh: ArrayMesh = space.get_node("MeshInstance3D").mesh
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
			"triangle %d is wound inside out" % (triangle / 3)
		)


func test_the_top_face_is_level_so_the_riser_is_vertical() -> void:
	# Discrete risers, never smoothed slopes: every top corner is at the hex's
	# own height. https://github.com/snackpackgames/cosmicparade/issues/28
	var space := _space(Vector2i.ZERO, 1)
	var mesh: ArrayMesh = space.get_node("MeshInstance3D").mesh
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var top := Elevation.height_for_depth(1)
	for vertex: Vector3 in vertices:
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


## The grout band in `realm/hex_surface.gdshader` is gated on the model-space normal's `y`,
## because every fragment of a riser sits exactly on the hex boundary and the band would
## otherwise swallow the whole side face -- and speckle it, at that exact equality. The gate
## only works while the top fan carries `Vector3.UP` and the risers carry horizontal normals,
## so this pins the mesh invariant the shader leans on.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_the_top_face_is_the_only_part_the_grout_gate_lets_through() -> void:
	var space := _space(Vector2i(1, -2), 2)
	var mesh: ArrayMesh = space.get_node("MeshInstance3D").mesh
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var top := Elevation.height_for_depth(2)
	for i in vertices.size():
		# `0.5` is the gate's own threshold, so this asks the mesh the question the shader asks.
		var lets_grout_through := normals[i].y > 0.5
		if lets_grout_through:
			# Not an exact `Vector3.UP` comparison: `ArrayMesh` stores normals compressed, so a
			# vertex authored as straight up reads back about 1.5e-5 off it. That is nowhere near
			# the gate's threshold, which is the whole point -- but it is not equality.
			assert_almost_eq(
				normals[i].y, 1.0, 0.001, "vertex %d: a top normal must point up" % i
			)
			assert_lt(
				Vector2(normals[i].x, normals[i].z).length(),
				0.001,
				"vertex %d: a top normal must not lean" % i
			)
			assert_almost_eq(
				vertices[i].y, top, 0.0001, "vertex %d is grouted but not on the top face" % i
			)
		else:
			assert_almost_eq(
				normals[i].y, 0.0, 0.0001, "vertex %d: a riser normal must be horizontal" % i
			)


## The shader reads only `xz`, so a hex has to keep its footprint as it rises or a raised hex
## would lose its grout. https://github.com/snackpackgames/cosmicparade/issues/163
func test_raising_a_hex_does_not_move_its_top_face_sideways() -> void:
	var flat := _space(Vector2i.ZERO, 0)
	var raised := _space(Vector2i.ZERO, 4)
	var flat_vertices: PackedVector3Array = (
		flat.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	)
	var raised_vertices: PackedVector3Array = (
		raised.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	)
	for i in 18:
		assert_almost_eq(raised_vertices[i].x, flat_vertices[i].x, 0.0001)
		assert_almost_eq(raised_vertices[i].z, flat_vertices[i].z, 0.0001)


## The risers carry their own grout, and the shader cannot know how tall this hex stands: one
## material serves the whole board, so the top height cannot be a uniform. UV2 carries how far
## each vertex sits below its own hex's top face instead, which is what lets the band find the
## lip of a wall. https://github.com/snackpackgames/cosmicparade/issues/163
func test_uv2_carries_how_far_each_vertex_falls_below_the_top_face() -> void:
	var space := _space(Vector2i(-1, 2), 3)
	var arrays: Array = space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var drops: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var top := Elevation.height_for_depth(3)
	assert_eq(drops.size(), vertices.size(), "every vertex needs its own drop")
	for i in vertices.size():
		assert_almost_eq(
			drops[i].x, top - vertices[i].y, 0.0001, "vertex %d carries the wrong drop" % i
		)


func test_the_top_face_falls_no_distance_at_all_below_itself() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var arrays: Array = space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var drops: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	for i in normals.size():
		if normals[i].y > 0.5:
			assert_almost_eq(drops[i].x, 0.0, 0.0001, "top vertex %d should not fall" % i)


## Which of this hex's six edges face nothing, carried to the shader in UV2.y so the board's
## outer lid can break into loose stones. It cannot be a uniform: one material serves every
## space on the board. https://github.com/snackpackgames/cosmicparade/issues/165
##
## The lid's fan is already one triangle per edge -- `(centre, corners[i], corners[i + 1])` --
## so an edge's exposure written onto its own two corners and 0 onto the centre is its own
## falloff, with no extra channel and no extra vertices. Each triangle contributes three
## vertices and each riser six, so edge `i`'s lid runs from index `9 * i`.
func test_an_exposed_edge_marks_only_its_own_two_corners() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var exposed: Array[bool] = [true, false, false, false, false, false]
	space.set_exposure(exposed)
	var arrays: Array = space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	assert_almost_eq(uv2[0].y, 0.0, 0.0001, "the hex centre is never exposed")
	assert_almost_eq(uv2[1].y, 1.0, 0.0001)
	assert_almost_eq(uv2[2].y, 1.0, 0.0001)
	assert_almost_eq(uv2[3].y, 0.0, 0.0001, "a riser never breaks: it has no bottom face")
	assert_almost_eq(uv2[10].y, 0.0, 0.0001, "edge 1 is interior and shares a corner with 0")
	assert_almost_eq(uv2[11].y, 0.0, 0.0001)


func test_exposure_survives_the_mesh_being_rebuilt() -> void:
	# `set_depth` rebuilds the mesh, and `_restore_generated_state` and `RealmBoard.rebuild`
	# both call it. Exposure that only lived in the old arrays would silently vanish.
	var space := _space(Vector2i.ZERO, 1)
	space.set_exposure([true, true, false, false, false, false] as Array[bool])
	space.set_depth(3)
	var uv2: PackedVector2Array = (
		space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	)
	assert_almost_eq(uv2[1].y, 1.0, 0.0001, "edge 0 is still exposed after the rebuild")


func test_a_space_with_no_exposure_set_is_interior_everywhere() -> void:
	var space := _space(Vector2i.ZERO, 0)
	var uv2: PackedVector2Array = (
		space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	)
	for drop: Vector2 in uv2:
		assert_almost_eq(drop.y, 0.0, 0.0001)
