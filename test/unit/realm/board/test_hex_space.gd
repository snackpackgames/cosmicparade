extends GutTest
## A single hex space: two authored faces standing from its own top face down to the board base.

const SCENE := preload("res://realm/board/hex_space.tscn")
const LID_MESH := "res://assets/realm/hex_lid.res"
const RISER_MESH := "res://assets/realm/hex_riser.res"


## The two faces are separate nodes rather than two surfaces of one mesh, so tests name the
## node they mean. https://github.com/snackpackgames/cosmicparade/issues/165
func _arrays(space: HexSpace, face: String) -> Array:
	return (space.get_node(face) as MeshInstance3D).mesh.surface_get_arrays(0)


func _space(hex: Vector2i, depth: int) -> HexSpace:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(hex, BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i.ZERO)
	space.set_depth(depth)
	return space


# The scene carries the structure, so the three nodes and the layer exist before anything
# configures the space. https://github.com/snackpackgames/cosmicparade/issues/148
func test_the_scene_brings_its_own_body_and_both_faces() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	assert_not_null(space.get_node_or_null("Lid"), "the lid is authored, not built")
	assert_not_null(space.get_node_or_null("Riser"), "and so is the riser")
	assert_not_null(space.get_node_or_null("CollisionShape3D"), "and so is the shape's node")
	assert_eq(space.collision_layer, 1, "realm_space is bit 1, set in the inspector")
	assert_eq(space.collision_mask, 0, "the board detects nothing")


## Each face is its own node with its own mesh and its own material, so a biome can later
## replace what grows on a hex without touching the stone it sits on.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_each_face_is_its_own_node_wearing_its_own_material() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var lid: MeshInstance3D = space.get_node("Lid")
	var riser: MeshInstance3D = space.get_node("Riser")
	assert_eq(lid.mesh, load(LID_MESH), "the lid is authored")
	assert_eq(riser.mesh, load(RISER_MESH), "so is the riser")
	assert_eq(
		(lid.material_override as ShaderMaterial).shader,
		load("res://realm/board/lid_surface.gdshader")
	)
	assert_eq(
		(riser.material_override as ShaderMaterial).shader,
		load("res://realm/board/riser_surface.gdshader")
	)


## A hex's height is derived from the influence on it (`adr/0014`), so it is a transform and
## never geometry: no committed file holds a height, and the mesh is the same at every depth.
func test_a_hexs_height_is_its_transform_and_not_its_geometry() -> void:
	for depth in [0, 1, 4]:
		var space := _space(Vector2i.ZERO, depth)
		var top := Elevation.height_for_depth(depth)
		assert_almost_eq(space.position.y, top, 0.0001, "depth %d sits at its top" % depth)
		var riser: MeshInstance3D = space.get_node("Riser")
		assert_almost_eq(
			riser.scale.y,
			top - HexSpace.BASE_Y,
			0.0001,
			"depth %d's wall must reach BASE_Y" % depth
		)
		assert_almost_eq(space.get_node("Lid").scale.y, 1.0, 0.0001, "the lid never scales")


## A flat hex has the *tallest* wall, not the shortest: `scale.y` is largest at depth 0, because
## every hex drops to the same board base however high its top face stands.
## https://github.com/snackpackgames/cosmicparade/issues/39
func test_a_flat_hex_still_has_a_wall_reaching_the_board_base() -> void:
	var riser: MeshInstance3D = _space(Vector2i.ZERO, 0).get_node("Riser")
	assert_almost_eq(riser.scale.y, -HexSpace.BASE_Y, 0.0001)
	assert_gt(riser.scale.y, 0.0, "a wall is never inverted")


## The editor preview generates two materials, a collision shape and two transforms onto nodes
## the scene owns, so all of that is dropped before a save writes the file. A derived height
## could drift from what the runtime makes (`adr/0014`), so none of it may land on disk.
##
## The two meshes are the opposite case: they are authored now, and wiping them would write an
## empty body over the art. https://github.com/snackpackgames/cosmicparade/issues/148
func test_the_transforms_do_not_survive_a_save_but_the_meshes_do() -> void:
	var space := _space(Vector2i.ZERO, 3)
	space._clear_generated_state()
	assert_almost_eq(space.position.y, 0.0, 0.0001, "a derived height must not reach disk")
	assert_almost_eq(space.get_node("Riser").scale.y, 1.0, 0.0001, "nor a derived scale")
	assert_not_null(space.get_node("Lid").mesh, "but the lid is authored and stays")
	assert_not_null(space.get_node("Riser").mesh, "and so is the riser")
	assert_null(space.get_node("Lid").material_override, "the materials are generated")
	assert_null(space.get_node("Riser").material_override, "both of them")
	assert_null(space.get_node("CollisionShape3D").shape, "and so is the collision prism")


func test_everything_generated_comes_back_after_the_save() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var lid: Material = (space.get_node("Lid") as MeshInstance3D).material_override
	var riser: Material = (space.get_node("Riser") as MeshInstance3D).material_override
	space._clear_generated_state()
	space._restore_generated_state()
	assert_eq(
		(space.get_node("Lid") as MeshInstance3D).material_override, lid, "the same lid comes back"
	)
	assert_eq(
		(space.get_node("Riser") as MeshInstance3D).material_override, riser, "and the same riser"
	)
	assert_not_null(space.get_node("CollisionShape3D").shape, "and the prism is rebuilt")
	assert_almost_eq(space.top_height(), Elevation.height_for_depth(2), 0.0001, "same depth")


func test_it_is_a_passive_target_on_realm_space() -> void:
	var space := _space(Vector2i.ZERO, 0)
	assert_eq(space.collision_layer, 1, "realm_space is bit 1")
	assert_eq(space.collision_mask, 0, "the board detects nothing")


## The body's xz is the hex centre as it always was. Its y is the hex's top face now, because
## one move on the body carries both faces and the collision prism together.
func test_it_sits_at_its_hex_centre_in_xz_and_at_its_top_face_in_y() -> void:
	var space := _space(Vector2i(2, -1), 2)
	var centre := HexCoordinates.center_of(Vector2i(2, -1))
	assert_almost_eq(space.position.x, centre.x, 0.0001)
	assert_almost_eq(space.position.z, centre.z, 0.0001)
	assert_almost_eq(space.position.y, Elevation.height_for_depth(2), 0.0001)


func test_a_flat_hex_still_has_a_body_with_a_top_face_at_board_level() -> void:
	var space := _space(Vector2i.ZERO, 0)
	assert_almost_eq(space.top_height(), 0.0, 0.0001)
	assert_eq(space.get_shape_owners().size(), 1)


func test_its_top_face_rises_with_its_depth() -> void:
	assert_almost_eq(_space(Vector2i.ZERO, 3).top_height(), Elevation.height_for_depth(3), 0.0001)


## The prism is built in the body's own space, and the body now stands at the hex's top face, so
## its top ring is at local zero and its base reaches down to wherever `BASE_Y` is from there.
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
	assert_almost_eq(
		heights[0], HexSpace.BASE_Y - Elevation.height_for_depth(2), 0.0001, "down to the base"
	)
	assert_almost_eq(heights[1], 0.0, 0.0001, "and up to the body's own origin")


## Discrete risers, never smoothed slopes: every top corner is at the hex's own height.
## https://github.com/snackpackgames/cosmicparade/issues/28
func test_the_top_face_is_level_and_the_riser_stays_within_its_own_hex() -> void:
	var space := _space(Vector2i.ZERO, 1)
	for vertex: Vector3 in _arrays(space, "Lid")[Mesh.ARRAY_VERTEX]:
		assert_almost_eq(vertex.y, 0.0, 0.0001, "a lid vertex is on the top face")
	# Not "top or base" any more: a bevelled rim puts vertices between the two, which is the
	# point of it. What must hold is that a hex's geometry never leaves its own span -- that is
	# what keeps risers discrete rather than smoothing into their neighbours.
	for vertex: Vector3 in _arrays(space, "Riser")[Mesh.ARRAY_VERTEX]:
		assert_lt(vertex.y, 0.0001, "a riser vertex at y=%f rises above its own lid" % vertex.y)
		assert_gt(
			vertex.y,
			-HexSpace.RISER_HEIGHT - 0.0001,
			"a riser vertex at y=%f falls below its own base" % vertex.y
		)


## Each face's shader is written for the face it dresses -- the lid measures a band against the
## inradius, which is degenerate on a wall -- so the split has to be clean: every lid normal
## straight up, every riser normal horizontal. The bake's filter is what guarantees it.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_the_lid_holds_the_top_face_and_the_riser_holds_the_walls() -> void:
	var space := _space(Vector2i(1, -2), 2)
	for normal: Vector3 in _arrays(space, "Lid")[Mesh.ARRAY_NORMAL]:
		assert_gt(normal.y, 0.99, "a lid normal must point up")
	# Not "horizontal" any more: a bevelled rim is sloped, and the filter admits any normal
	# that is not vertical. Vertical is the only degenerate case for the riser's frame.
	for normal: Vector3 in _arrays(space, "Riser")[Mesh.ARRAY_NORMAL]:
		assert_lt(absf(normal.y), 0.99, "a riser normal must not be vertical")
		assert_gt(
			Vector2(normal.x, normal.z).length(), 0.01, "a riser normal needs a facing"
		)


## Changing depth moves two transforms. It used to rebuild two mesh surfaces and a shape, and
## the test that caught that is kept: nothing may accumulate.
func test_changing_depth_adds_nothing_to_the_hex() -> void:
	var space := _space(Vector2i.ZERO, 1)
	var before: int = space.get_child_count()
	space.set_depth(4)
	assert_eq(space.get_child_count(), before)
	assert_almost_eq(space.top_height(), Elevation.height_for_depth(4), 0.0001)


## The shaders read world xz, so a hex has to keep its footprint as it rises or a raised hex
## would lose its grout. Both faces share one mesh across the whole board now, so this holds by
## construction -- what the test guards is that nothing starts scaling them sideways.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_raising_a_hex_does_not_move_its_footprint_sideways() -> void:
	for depth in [0, 4]:
		var space := _space(Vector2i.ZERO, depth)
		for face: String in ["Lid", "Riser"]:
			var node: MeshInstance3D = space.get_node(face)
			assert_almost_eq(node.scale.x, 1.0, 0.0001, "%s must not scale in x" % face)
			assert_almost_eq(node.scale.z, 1.0, 0.0001, "%s must not scale in z" % face)
			assert_almost_eq(node.position.x, 0.0, 0.0001, "%s must not slide in x" % face)
			assert_almost_eq(node.position.z, 0.0, 0.0001, "%s must not slide in z" % face)


## `drop` is `MODEL_MATRIX[3].y - world_vertex.y`, so the riser node's origin has to be the
## hex's top face at every depth. UV2 used to carry this per vertex.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_riser_nodes_origin_is_the_hexs_top_face() -> void:
	for depth in [0, 2, 4]:
		var space := _space(Vector2i(1, -2), depth)
		var riser: MeshInstance3D = space.get_node("Riser")
		assert_almost_eq(
			riser.global_position.y,
			space.top_height(),
			0.0001,
			"depth %d: the lip band would be offset" % depth
		)


func test_the_mesh_carries_no_uv2_for_the_shader_to_read() -> void:
	for path: String in [LID_MESH, RISER_MESH]:
		var arrays: Array = (load(path) as ArrayMesh).surface_get_arrays(0)
		assert_null(arrays[Mesh.ARRAY_TEX_UV2], "the drop comes from the model matrix now")


## The only automatable gate on the shader change itself. Nothing writes UV2 any more -- the
## authored meshes carry none -- so a riser shader still reading it would sample a channel that
## is always zero, putting the lip band across the whole wall instead of at its top. A render
## is the only other thing that could catch it, and `test_surface_shader.gd` already sets the
## precedent for asserting on shader source.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_riser_shader_does_not_read_a_channel_nothing_writes() -> void:
	var source := FileAccess.get_file_as_string("res://realm/board/riser_surface.gdshader")
	assert_gt(source.length(), 0, "the riser shader is unreadable")
	# Comments are stripped first: the shader's own history mentions the channel it used to
	# read, and a test about code should not be failed by prose about code.
	var code := ""
	for line: String in source.split("\n"):
		var stripped := line.strip_edges()
		if not stripped.begins_with("//"):
			code += stripped + "\n"
	assert_false(code.contains("UV2"), "nothing writes UV2; the drop comes from MODEL_MATRIX")
	assert_string_contains(code, "MODEL_MATRIX[3].y")


## Vector2i.ZERO is the frame's identity: a space framed at the origin sits where it always has.
func test_the_origin_frame_leaves_a_space_where_it_was() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(2, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i.ZERO)
	var centre := HexCoordinates.center_of(Vector2i(2, -1))
	assert_almost_eq(space.position.x, centre.x, 0.0001)
	assert_almost_eq(space.position.z, centre.z, 0.0001)


## Under a wing, a space sits at its offset from the anchor -- so that once the wing itself sits
## at the anchor, the space lands where the board says it goes.
func test_a_framed_space_sits_at_its_offset_from_the_frame() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(6, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i(5, -1))
	var expected := (
		HexCoordinates.center_of(Vector2i(6, -1)) - HexCoordinates.center_of(Vector2i(5, -1))
	)
	assert_almost_eq(space.position.x, expected.x, 0.0001)
	assert_almost_eq(space.position.z, expected.z, 0.0001)


## The anti-goal. `HexCursor.hex_under_pointer` reads this off the collider; a wing-local offset
## here is the second coordinate space `adr/0015` forbids.
func test_a_framed_space_still_calls_itself_by_its_board_coordinate() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(6, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i(5, -1))
	assert_eq(space.hex, Vector2i(6, -1), "a space is its board hex wherever it is parented")


## A frame at the origin makes the offset and the absolute position identical, which would hide
## a frame applied twice. This is the case that does not.
func test_a_frame_away_from_the_origin_is_not_applied_twice() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(5, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i(5, -1))
	assert_almost_eq(space.position.x, 0.0, 0.0001, "a space at its own frame sits at zero")
	assert_almost_eq(space.position.z, 0.0, 0.0001)


## Height follows the influence on a hex, not its wing, so y is absolute whatever the frame.
func test_the_frame_does_not_move_a_space_vertically() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(6, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i(5, -1))
	space.set_depth(3)
	assert_almost_eq(space.position.y, Elevation.height_for_depth(3), 0.0001)


func test_a_fresh_space_shows_no_refusal() -> void:
	var space := _space(Vector2i.ZERO, 0)
	assert_false(space.is_refused())
	assert_false((space.get_node("RefusalMark") as Node3D).visible)


func test_a_refusal_mark_is_never_written_to_a_save_but_returns_after() -> void:
	var space := _space(Vector2i.ZERO, 1)
	space.show_refusal(true)
	space._clear_generated_state()
	assert_false(space.is_refused(), "a showing mark must not reach disk")
	space._restore_generated_state()
	assert_true(space.is_refused(), "and the viewport looks the same after the save")


func test_show_influence_sets_both_faces_instance_uniforms() -> void:
	var space := _space(Vector2i.ZERO, 2)
	space.show_influence(Color(0.2, 0.6, 0.95), 0.775, true)
	for face in ["Lid", "Riser"]:
		var mesh := space.get_node(face) as MeshInstance3D
		assert_eq(mesh.get_instance_shader_parameter("influence_color"), Color(0.2, 0.6, 0.95))
		assert_almost_eq(mesh.get_instance_shader_parameter("influence_strength"), 0.775, 0.0001)
		assert_almost_eq(mesh.get_instance_shader_parameter("at_ceiling"), 1.0, 0.0001)


func test_a_bare_hex_shows_no_influence() -> void:
	var space := _space(Vector2i.ZERO, 0)
	space.show_influence(Color.BLACK, 0.0, false)
	var lid := space.get_node("Lid") as MeshInstance3D
	assert_almost_eq(lid.get_instance_shader_parameter("influence_strength"), 0.0, 0.0001)


func _effect_with_cover() -> InfluenceEffect:
	var effect := InfluenceEffect.new()
	effect.cover_colors = PackedColorArray([Color.RED, Color.BLUE])
	return effect


func test_set_cover_shows_the_cover_and_joins_biome_ground() -> void:
	var space := _space(Vector2i.ZERO, 1)
	var effect := InfluenceEffect.new()
	effect.cover_colors = PackedColorArray([Color.RED, Color.BLUE])
	space.set_cover(effect)
	var cover := space.get_node("GroundCover") as MeshInstance3D
	assert_true(cover.visible)
	assert_true(space.has_cover())
	assert_eq(cover.get_instance_shader_parameter("cover_a"), Color.RED)
	assert_eq(cover.get_instance_shader_parameter("cover_b"), Color.BLUE)
	assert_eq(space.collision_layer, 1 | HexSpace.BIOME_GROUND_LAYER)


func test_clearing_the_cover_leaves_biome_ground_and_hides_it_after_the_transition() -> void:
	var space := _space(Vector2i.ZERO, 1)
	space.set_cover(_effect_with_cover())
	space.set_cover(null)
	assert_false(space.has_cover())
	assert_eq(space.collision_layer, 1)
	await wait_seconds(HexSpace.COVER_TRANSITION + 0.1)
	assert_false((space.get_node("GroundCover") as MeshInstance3D).visible)


func test_a_cover_cleared_mid_grow_shrinks_from_where_it_was() -> void:
	var space := _space(Vector2i.ZERO, 1)
	space.set_cover(_effect_with_cover())
	await wait_seconds(HexSpace.COVER_TRANSITION * 0.5)
	var cover := space.get_node("GroundCover") as MeshInstance3D
	var mid := cover.scale.x
	space.set_cover(null)
	await wait_process_frames(1)
	assert_lt(cover.scale.x, mid + 0.0001, "reverses rather than restarting from full size")


func test_a_cover_set_again_mid_shrink_stays_visible() -> void:
	var space := _space(Vector2i.ZERO, 1)
	space.set_cover(_effect_with_cover())
	await wait_seconds(HexSpace.COVER_TRANSITION + 0.1)
	space.set_cover(null)
	space.set_cover(_effect_with_cover())
	await wait_seconds(HexSpace.COVER_TRANSITION + 0.1)
	assert_true((space.get_node("GroundCover") as MeshInstance3D).visible)
	assert_almost_eq((space.get_node("GroundCover") as MeshInstance3D).scale.x, 1.0, 0.0001)


func test_attach_parents_a_node_under_the_space() -> void:
	var space := _space(Vector2i(2, -1), 0)
	var node := Node3D.new()
	space.attach(node)
	assert_eq(node.get_parent(), space)
