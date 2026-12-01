extends GutTest
## One sweep: is the piece placeable anywhere, and which requirements does nothing satisfy.


func _stool() -> Furniture:
	return load("res://data/realm/furniture/mushroom_stool.tres")


func _bench() -> Furniture:
	return load("res://data/realm/furniture/fern_bench.tres")


func _stool_at(hex: Vector2i) -> BoardPiece:
	var state := RealmState.new(RealmGeometry.new())
	var stool: BoardPiece = autofree(BoardPiece.create(_stool(), state))
	stool.set_pose(0, [hex] as Array[Vector2i])
	return stool


# A piece awaiting a target: no hexes, because it stands nowhere yet.
func _unplaced(
	definition: PieceDefinition, state: RealmState, grab_offset := Vector2i.ZERO
) -> BoardPiece:
	var piece: BoardPiece = autofree(BoardPiece.create(definition, state))
	piece.carriable().grab_offset = grab_offset
	return piece


func _flank_the_centre_line_with_forest(state: RealmState) -> void:
	state.place(_stool_at(Vector2i(-1, 1)))
	state.place(_stool_at(Vector2i(1, 1)))


func _piece(criteria: Array[PlacementCriterion]) -> Furniture:
	var piece := Furniture.new()
	piece.carriable = CarriableSpec.new()
	piece.carriable.criteria = criteria
	var projection := InfluenceProjectionSpec.new()
	projection.domain = Domain.Kind.GALE
	projection.reach = 1
	piece.projection = projection
	return piece


func _forest_two() -> DomainInfluenceCriterion:
	var influence := DomainInfluenceCriterion.new()
	influence.domain = Domain.Kind.FOREST
	influence.minimum = 2
	return influence


func test_an_unencumbered_piece_is_placeable_on_an_empty_board() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var survey := PlacementRules.survey(
		_unplaced(_piece([] as Array[PlacementCriterion]), state), state
	)
	assert_true(survey.placeable)
	assert_eq(survey.unsatisfiable, [])


func test_a_requirement_nothing_satisfies_is_named() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var survey := PlacementRules.survey(
		_unplaced(_piece([_forest_two()] as Array[PlacementCriterion]), state), state
	)
	assert_false(survey.placeable)
	assert_eq(survey.unsatisfiable.size(), 1)
	assert_eq(survey.unsatisfiable[0].describe(), "Forest >= 2")


func test_every_individually_unsatisfiable_requirement_is_named_not_just_the_first() -> void:
	var height := HeightCriterion.new()
	height.min_depth = 1
	var state := RealmState.new(RealmGeometry.new())
	var survey := PlacementRules.survey(
		_unplaced(_piece([_forest_two(), height] as Array[PlacementCriterion]), state), state
	)
	assert_eq(survey.unsatisfiable.size(), 2, "the whole errand, not its first leg")


func test_a_satisfiable_requirement_is_not_named() -> void:
	var state := RealmState.new(RealmGeometry.new())
	_flank_the_centre_line_with_forest(state)
	var survey := PlacementRules.survey(
		_unplaced(_piece([_forest_two()] as Array[PlacementCriterion]), state), state
	)
	assert_true(survey.placeable)
	assert_eq(survey.unsatisfiable, [])


func test_requirements_satisfiable_apart_but_not_together_name_nothing() -> void:
	var state := RealmState.new(RealmGeometry.new())
	_flank_the_centre_line_with_forest(state)
	var position := BoardPositionCriterion.new()
	position.require_edge = true
	var survey := PlacementRules.survey(
		_unplaced(_piece([_forest_two(), position] as Array[PlacementCriterion]), state), state
	)
	assert_false(survey.placeable, "the stools' reach never touches the rim")
	assert_eq(survey.unsatisfiable, [], "each one passes somewhere, just not together")


func test_the_sweep_considers_every_hex_and_every_orientation() -> void:
	var state := RealmState.new(RealmGeometry.new())
	_flank_the_centre_line_with_forest(state)
	assert_true(PlacementRules.survey(_unplaced(_bench(), state, Vector2i(1, 0)), state).placeable)


# Review Focus 5: a derivation never needs the scene tree, and never disturbs the piece it asks.
func test_a_survey_never_moves_or_reparents_the_piece() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var parent: Node3D = add_child_autofree(Node3D.new())
	var piece := _unplaced(_bench(), state, Vector2i(1, 0))
	parent.add_child(piece)
	PlacementRules.survey(piece, state)
	assert_eq(piece.get_parent(), parent, "still where it was put")
	assert_eq(piece.hexes, [] as Array[Vector2i], "still standing nowhere")
	assert_eq(piece.orientation, 0)
	assert_eq(piece.carriable().grab_offset, Vector2i(1, 0))
	assert_eq(state.placements.size(), 0, "and nothing was written to the board")
	var outside := _unplaced(_bench(), state, Vector2i(1, 0))
	assert_false(PlacementRules.survey(outside, state).placeable, "Forest >= 2, answered off-tree")
	assert_false(outside.is_inside_tree())
