extends GutTest
## A board piece: a node built from its recipe, with one component child per capability it names.


func _state() -> RealmState:
	return RealmState.new(RealmGeometry.new())


func _fruit(domain: Domain.Kind) -> Fruit:
	var fruit := Fruit.new()
	fruit.domain = domain
	return fruit


func _definition(
	shape: Footprint.Shape,
	criteria: Array[PlacementCriterion] = [],
	projection: InfluenceProjectionSpec = null,
	vessel: VesselSpec = null,
	reading: InfluenceReadingSpec = null
) -> PieceDefinition:
	var carriable := CarriableSpec.new()
	carriable.shape = shape
	carriable.criteria = criteria
	var definition := PieceDefinition.new()
	definition.carriable = carriable
	definition.projection = projection
	definition.vessel = vessel
	definition.reading = reading
	return definition


func _projection(domain: Domain.Kind, reach: int, from_vessel := false) -> InfluenceProjectionSpec:
	var projection := InfluenceProjectionSpec.new()
	projection.domain = domain
	projection.reach = reach
	projection.from_vessel = from_vessel
	return projection


func _shrine_definition() -> PieceDefinition:
	return _definition(
		Footprint.Shape.SINGLE, [], _projection(Domain.Kind.FOREST, 2, true), VesselSpec.new()
	)


func _bench_definition() -> PieceDefinition:
	var definition := _definition(
		Footprint.Shape.STRAIGHT, [], _projection(Domain.Kind.FOREST, 1)
	)
	definition.carriable.anchor = Vector2i(1, 0)
	return definition


func _piece(definition: PieceDefinition, state := _state()) -> BoardPiece:
	return autofree(BoardPiece.create(definition, state))


func _at(hex: Vector2i) -> Array[Vector2i]:
	return [hex] as Array[Vector2i]


# A piece standing on the board: posed and indexed, the way a commit leaves it.
func _placed(
	definition: PieceDefinition, state: RealmState, hexes: Array[Vector2i], orientation := 0
) -> BoardPiece:
	var piece := _piece(definition, state)
	piece.set_pose(orientation, hexes)
	state.place(piece)
	return piece


func _stool_definition() -> PieceDefinition:
	return _definition(Footprint.Shape.SINGLE, [], _projection(Domain.Kind.FOREST, 1))


func _prisms(piece: BoardPiece) -> PrismStack:
	return piece.get_node("Prisms")


func test_a_piece_has_exactly_the_components_its_recipe_names() -> void:
	var bare := _piece(_definition(Footprint.Shape.SINGLE))
	assert_not_null(bare.carriable())
	assert_null(bare.projector())
	assert_null(bare.vessel())
	assert_null(bare.reader())


func test_an_altar_like_recipe_gets_a_reader_and_nothing_to_project() -> void:
	var altar := _piece(
		_definition(Footprint.Shape.TRIANGLE, [], null, null, InfluenceReadingSpec.new())
	)
	assert_not_null(altar.reader())
	assert_null(altar.projector())


func test_a_shrine_recipe_gets_a_vessel_and_a_projector() -> void:
	var shrine := _piece(_shrine_definition())
	assert_not_null(shrine.vessel())
	assert_not_null(shrine.projector())
	assert_eq(shrine.vessel().name, BoardPiece.VESSEL)
	assert_eq(shrine.projector().name, BoardPiece.PROJECTOR)


# Review Focus 1: the recipe is shared, what a vessel holds is not.
# https://github.com/snackpackgames/cosmicparade/issues/135
func test_two_pieces_from_one_recipe_never_share_a_vessel() -> void:
	var definition := _shrine_definition()
	var first := _piece(definition)
	var second := _piece(definition)
	first.vessel().accept_offering(_fruit(Domain.Kind.FLAME))
	assert_false(second.vessel().holds_offering())


# https://github.com/snackpackgames/cosmicparade/issues/37
func test_a_piece_that_projects_nothing_has_a_null_zone_not_an_empty_one() -> void:
	var bare := _piece(_definition(Footprint.Shape.SINGLE))
	bare.set_pose(0, _at(Vector2i.ZERO))
	assert_null(bare.zone())
	assert_null(bare.zone_over(_at(Vector2i.ZERO)))


func test_an_empty_shrine_projects_nothing() -> void:
	assert_null(_piece(_shrine_definition()).zone_over(_at(Vector2i.ZERO)))


func test_a_fed_shrine_projects_its_offerings_domain_at_reach_two() -> void:
	var shrine := _piece(_shrine_definition())
	shrine.vessel().accept_offering(_fruit(Domain.Kind.FLAME))
	var zone := shrine.zone_over(_at(Vector2i.ZERO))
	assert_eq(zone.domain, Domain.Kind.FLAME)
	assert_eq(zone.hex_count(), 19)


func test_furniture_projects_its_authored_domain_at_its_authored_reach() -> void:
	var piece := _piece(_definition(Footprint.Shape.SINGLE, [], _projection(Domain.Kind.GALE, 1)))
	piece.set_pose(0, _at(Vector2i.ZERO))
	assert_eq(piece.zone().domain, Domain.Kind.GALE)
	assert_eq(piece.zone().hex_count(), 7)


func test_setting_a_pose_writes_nothing_to_the_state() -> void:
	var state := _state()
	var piece := _piece(_bench_definition(), state)
	piece.set_pose(2, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	assert_eq(piece.orientation, 2)
	assert_eq(piece.hexes.size(), 3)
	assert_null(state.occupant_at(Vector2i.ZERO))


# https://github.com/snackpackgames/cosmicparade/issues/127
func test_a_piece_stands_on_the_board_only_once_it_has_hexes() -> void:
	var piece := _piece(_definition(Footprint.Shape.SINGLE))
	assert_false(piece.stands_on_the_board())
	piece.set_pose(0, _at(Vector2i.ZERO))
	assert_true(piece.stands_on_the_board())


# Review Focus 5: a component's answers work on a node that is not in the tree. Both verdicts are
# known: the centre line fits the bare core, and (3, 0) leaves (4, 0) hanging off it.
func test_a_piece_never_added_to_the_tree_still_answers_where_it_would_stand() -> void:
	var piece := _piece(_bench_definition())
	piece.carriable().grab_offset = Vector2i(1, 0)
	assert_eq(piece.carriable().hexes_at(Vector2i.ZERO, 0).size(), 3)
	assert_false(piece.is_inside_tree())
	assert_true(piece.carriable().verdict_at(Vector2i.ZERO, 0).allowed)
	assert_false(piece.carriable().verdict_at(Vector2i(3, 0), 0).allowed)


func test_the_carriable_takes_its_shape_and_turns_from_the_recipe() -> void:
	var piece := _piece(_bench_definition())
	assert_eq(piece.carriable().offsets, Footprint.offsets_for(Footprint.Shape.STRAIGHT))
	assert_eq(piece.carriable().orientation_count, 6)


func test_an_unplaced_piece_grabs_by_its_recipes_anchor() -> void:
	var piece := _piece(_bench_definition())
	assert_eq(piece.grab_offset_at(Vector2i.ZERO), Vector2i(1, 0))


func test_a_placed_piece_grabs_by_the_offset_of_the_hex_taken_hold_of() -> void:
	var piece := _piece(_bench_definition())
	piece.set_pose(0, [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5)] as Array[Vector2i])
	assert_eq(piece.grab_offset_at(Vector2i(7, 5)), Vector2i(2, 0))
	assert_eq(piece.grab_offset_at(Vector2i(5, 5)), Vector2i(0, 0))


func test_a_drawn_piece_sits_on_the_furniture_layer_and_detects_nothing() -> void:
	var piece := _piece(_bench_definition())
	piece.set_pose(0, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	piece.redraw([] as Array[InfluenceZone])
	assert_eq(_prisms(piece).collision_layer, 2)
	assert_eq(_prisms(piece).collision_mask, 0)
	assert_eq(_prisms(piece).prism_count(), 3)


func test_a_drawn_piece_wears_the_plain_surface() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/163
	var piece := _piece(_definition(Footprint.Shape.SINGLE))
	piece.set_pose(0, _at(Vector2i.ZERO))
	piece.redraw([] as Array[InfluenceZone])
	var instance := _mesh_instance_of(_prisms(piece))
	assert_eq(
		(instance.material_override as ShaderMaterial).shader,
		load("res://common/surface.gdshader")
	)


func test_a_held_piece_has_no_collision_so_the_cursor_ray_passes_through_it() -> void:
	var piece := _piece(_definition(Footprint.Shape.SINGLE))
	piece.carriable().hold(_at(Vector2i.ZERO), CarryVerdict.new(true))
	assert_eq(_prisms(piece).collision_layer, 0)
	assert_eq(_prisms(piece).prism_count(), 1)
	for node in _prisms(piece).get_children():
		assert_false(node is CollisionShape3D, "not solid")


func test_a_piece_drawn_after_being_held_is_solid_on_the_furniture_layer_again() -> void:
	var piece := _piece(_definition(Footprint.Shape.SINGLE))
	piece.carriable().hold(_at(Vector2i.ZERO), CarryVerdict.new(true))
	piece.set_pose(0, _at(Vector2i.ZERO))
	piece.redraw([] as Array[InfluenceZone])
	await wait_process_frames(1)
	assert_eq(_prisms(piece).collision_layer, 2)
	assert_eq(_prisms(piece).prism_count(), 1)


func test_a_held_piece_is_tinted_by_its_verdict() -> void:
	var piece := _piece(_definition(Footprint.Shape.SINGLE))
	piece.carriable().hold(_at(Vector2i.ZERO), CarryVerdict.new(true))
	assert_eq(_tint_of(piece), PrismStack.ALLOWED_TINT)
	piece.carriable().hold(_at(Vector2i.ZERO), CarryVerdict.new(false))
	await wait_process_frames(1)
	assert_eq(_tint_of(piece), PrismStack.REFUSED_TINT)


func test_a_held_piece_rides_the_height_its_own_zone_will_raise() -> void:
	# The ghost stands where the piece will: a placed Forest stool beside it plus its own Forest
	# zone overlap on its hex, which is depth 1. Either alone raises nothing.
	var state := _state()
	_placed(_stool_definition(), state, _at(Vector2i(1, 0)))
	var piece := _piece(
		_definition(Footprint.Shape.SINGLE, [], _projection(Domain.Kind.FOREST, 1)), state
	)
	piece.carriable().hold(_at(Vector2i.ZERO), CarryVerdict.new(true))
	assert_almost_eq(_prisms(piece).position.y, Elevation.height_for_depth(1), 0.0001)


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


func _tint_of(piece: BoardPiece) -> Color:
	var material := _mesh_instance_of(_prisms(piece)).material_override as StandardMaterial3D
	return material.albedo_color


# The ghost is what the player stares at while aiming.
# https://github.com/snackpackgames/cosmicparade/issues/161
func test_every_face_of_a_held_piece_is_wound_so_it_is_not_culled() -> void:
	var piece := _piece(_definition(Footprint.Shape.SINGLE))
	piece.carriable().hold(_at(Vector2i.ZERO), CarryVerdict.new(true))
	_assert_wound_outward(_mesh_instance_of(_prisms(piece)).mesh as ArrayMesh)


# https://github.com/snackpackgames/cosmicparade/issues/59
func test_a_held_piece_spills_past_the_rim_and_stops_when_restored() -> void:
	var piece := _piece(_definition(Footprint.Shape.SINGLE, [], _projection(Domain.Kind.FOREST, 1)))
	piece.carriable().hold(_at(Vector2i(3, -1)), CarryVerdict.new(true))
	assert_eq(piece.projector().spilled_hexes().size(), 2)
	piece.carriable().restore()
	await wait_process_frames(1)
	assert_eq(piece.projector().spilled_hexes(), [] as Array[Vector2i])


# (2, -1) is on the rim of the bare core: the bench along the row from it stands on (1, -1),
# (2, -1) and (3, -1), on the board, and its zone spills past the edge while held.
func test_a_committed_piece_takes_the_pose_and_stops_spilling() -> void:
	var state := _state()
	var piece := _piece(_bench_definition(), state)
	piece.carriable().grab_offset = Vector2i(1, 0)
	var target := Vector2i(2, -1)
	piece.carriable().hold(piece.carriable().hexes_at(target, 0), CarryVerdict.new(true))
	assert_gt(piece.projector().spilled_hexes().size(), 0, "held at the rim, it spills")
	piece.carriable().commit(target, 0)
	await wait_process_frames(1)
	assert_eq(piece.hexes, piece.carriable().hexes_at(target, 0))
	for hex in piece.hexes:
		assert_true(state.geometry.has_hex(hex), "on the board at %s" % hex)
	assert_eq(piece.orientation, 0)
	assert_true(state.placements.has(piece), "the commit writes it to the state")
	assert_eq(state.occupant_at(target), piece)
	assert_eq(piece.projector().spilled_hexes(), [] as Array[Vector2i])


# --- One piece on the board: its hexes, its orientation and the zone it projects.


func test_a_piece_projects_one_zone_from_all_its_hexes() -> void:
	var piece := _piece(_bench_definition())
	piece.set_pose(0, Footprint.occupied(Footprint.Shape.STRAIGHT, 0, Vector2i.ZERO, Vector2i.ZERO))
	assert_eq(piece.zone().hex_count(), 13)
	assert_eq(piece.zone().domain, Domain.Kind.FOREST)


func test_a_piece_remembers_its_orientation() -> void:
	var piece := _piece(_stool_definition())
	piece.set_pose(4, _at(Vector2i.ZERO))
	assert_eq(piece.orientation, 4)


func test_a_drawn_piece_rides_the_height_of_the_ground_under_it() -> void:
	var piece := _piece(_stool_definition())
	piece.set_pose(0, _at(Vector2i.ZERO))
	var zones: Array[InfluenceZone] = [
		InfluenceZone.new(Domain.Kind.STONE, _at(Vector2i.ZERO)),
		InfluenceZone.new(Domain.Kind.STONE, _at(Vector2i.ZERO)),
	]
	piece.redraw(zones)
	assert_almost_eq(_prisms(piece).position.y, Elevation.height_for_depth(1), 0.0001)


func test_a_piece_told_to_draw_nothing_drops_its_prisms() -> void:
	var piece := _piece(_stool_definition())
	piece.set_pose(0, _at(Vector2i.ZERO))
	piece.redraw([] as Array[InfluenceZone])
	piece.clear_drawing()
	await wait_process_frames(1)
	assert_eq(_prisms(piece).prism_count(), 0)
	assert_eq(_prisms(piece).get_child_count(), 0, "no collision shape is left behind either")


func test_a_piece_hands_back_the_criteria_its_recipe_named() -> void:
	var criterion := ClearanceCriterion.new()
	var piece := _piece(_definition(Footprint.Shape.SINGLE, [criterion] as Array[PlacementCriterion]))
	assert_eq(piece.criteria(), [criterion] as Array[PlacementCriterion])


func test_a_piece_with_no_carriable_is_inert_rather_than_a_crash() -> void:
	var definition := _definition(Footprint.Shape.SINGLE)
	definition.carriable = null
	var piece := _piece(definition)
	assert_null(piece.carriable())
	assert_eq(piece.criteria().size(), 0)
	assert_eq(piece.grab_offset_at(Vector2i(3, 3)), Vector2i.ZERO)
	var survey := PlacementRules.survey(piece, _state())
	assert_false(survey.placeable)


# A piece whose recipe draws no body still stands on its footprint, but shows nothing there: the
# Mooring's fixture, whose look is the pier itself.
# https://github.com/snackpackgames/cosmicparade/issues/285
func test_a_piece_that_draws_no_body_shows_no_prisms() -> void:
	var definition := _bench_definition()
	definition.draws_body = false
	var piece := _piece(definition)
	piece.set_pose(0, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	piece.redraw([] as Array[InfluenceZone])
	assert_eq(_prisms(piece).prism_count(), 0)


func test_a_piece_draws_its_body_unless_told_not_to() -> void:
	assert_true(PieceDefinition.new().draws_body)
