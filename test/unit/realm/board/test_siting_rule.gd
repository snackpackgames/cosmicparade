extends GutTest
## The siting rule a board piece carries: siting first, then every criterion on every hex, judged
## against the board as it will be with the piece's own zone on it.


func _state() -> RealmState:
	return RealmState.new(RealmGeometry.new())


func _stool_at(hex: Vector2i) -> BoardPiece:
	var stool: BoardPiece = autofree(
		BoardPiece.create(load("res://data/realm/furniture/mushroom_stool.tres"), _state())
	)
	stool.set_pose(0, [hex] as Array[Vector2i])
	return stool


func _forest(reach := 1) -> InfluenceProjectionSpec:
	var projection := InfluenceProjectionSpec.new()
	projection.domain = Domain.Kind.FOREST
	projection.reach = reach
	return projection


func _definition(
	shape: Footprint.Shape,
	criteria: Array[PlacementCriterion] = [],
	projection: InfluenceProjectionSpec = null,
	vessel: VesselSpec = null
) -> PieceDefinition:
	var carriable := CarriableSpec.new()
	carriable.shape = shape
	carriable.criteria = criteria
	var definition := PieceDefinition.new()
	definition.carriable = carriable
	definition.projection = projection
	definition.vessel = vessel
	return definition


func _needs_forest(minimum: int) -> DomainInfluenceCriterion:
	var influence := DomainInfluenceCriterion.new()
	influence.domain = Domain.Kind.FOREST
	influence.minimum = minimum
	return influence


# fern_bench's criteria: Forest >= 2 and a level footprint.
func _bench_criteria() -> Array[PlacementCriterion]:
	var bench: PieceDefinition = load("res://data/realm/furniture/fern_bench.tres")
	return bench.carriable.criteria


func _piece(definition: PieceDefinition, state: RealmState) -> BoardPiece:
	return autofree(BoardPiece.create(definition, state))


func _judge(
	piece: BoardPiece, target: Vector2i, orientation: int, grab_offset := Vector2i.ZERO
) -> CarryVerdict:
	piece.carriable().grab_offset = grab_offset
	return piece.carriable().verdict_at(target, orientation)


func _bench(state: RealmState) -> BoardPiece:
	return _piece(_definition(Footprint.Shape.STRAIGHT, _bench_criteria(), _forest()), state)


func _stool(state: RealmState) -> BoardPiece:
	return _piece(_definition(Footprint.Shape.SINGLE, [], _forest()), state)


func test_an_unencumbered_piece_is_allowed_on_an_empty_board() -> void:
	var verdict := _judge(_stool(_state()), Vector2i.ZERO, 0)
	assert_true(verdict.allowed)
	assert_eq(verdict.failing_hexes, [] as Array[Vector2i])
	assert_eq(verdict.failing_requirements, [] as Array[CarryRequirement])


# Siting is refused first: the unsited hexes alone, and no requirement named.
func test_a_footprint_hanging_off_the_board_is_refused() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/59
	var verdict := _judge(_bench(_state()), Vector2i(3, 0), 0, Vector2i(1, 0))
	assert_false(verdict.allowed)
	assert_eq(verdict.failing_hexes, [Vector2i(4, 0)] as Array[Vector2i], "only the void hex")
	assert_eq(
		verdict.failing_requirements, [] as Array[CarryRequirement],
		"no criterion is named for a siting failure"
	)


func test_a_footprint_overlapping_another_piece_is_refused() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/51 — footprints never overlap.
	var state := _state()
	state.place(_stool_at(Vector2i.ZERO))
	var verdict := _judge(_stool(state), Vector2i.ZERO, 0)
	assert_false(verdict.allowed)
	assert_eq(verdict.failing_hexes, [Vector2i.ZERO] as Array[Vector2i])


func test_influence_may_overlap_even_though_footprints_may_not() -> void:
	var state := _state()
	state.place(_stool_at(Vector2i.ZERO))
	assert_true(_judge(_stool(state), Vector2i(1, 0), 0).allowed)


func test_a_failing_criterion_is_named_and_its_hexes_are_marked() -> void:
	var verdict := _judge(_bench(_state()), Vector2i.ZERO, 0, Vector2i(1, 0))
	assert_false(verdict.allowed)
	assert_eq(verdict.failing_hexes.size(), 3, "every hex of the footprint is short")
	assert_eq(verdict.failing_requirements.size(), 1)
	assert_eq(verdict.failing_requirements[0].describe(), "Forest >= 2")


func test_a_criterion_reads_the_board_as_it_will_be_with_the_piece_on_it() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/41 — two flanking Forest stools plus
	# the bench's own zone make Forest >= 2 on all three hexes.
	var state := _state()
	state.place(_stool_at(Vector2i(-1, 1)))
	state.place(_stool_at(Vector2i(1, 1)))
	assert_true(_judge(_bench(state), Vector2i.ZERO, 0, Vector2i(1, 0)).allowed)


func test_rotation_is_a_second_axis_of_escape_from_a_refusal() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/56
	var state := _state()
	state.place(_stool_at(Vector2i(2, 0)))
	var bench := _bench(state)
	assert_false(_judge(bench, Vector2i(1, 0), 0, Vector2i(1, 0)).allowed, "it collides")
	assert_false(
		_judge(bench, Vector2i(1, 0), 1, Vector2i(1, 0)).failing_hexes.has(Vector2i(2, 0)),
		"turned, it clears the stool"
	)


func test_several_failing_criteria_are_all_named_at_once() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/62 — never one at a time.
	var projection := InfluenceProjectionSpec.new()
	projection.domain = Domain.Kind.GALE
	var influence := DomainInfluenceCriterion.new()
	influence.domain = Domain.Kind.FLAME
	influence.minimum = 1
	var height := HeightCriterion.new()
	height.min_depth = 2
	var criteria: Array[PlacementCriterion] = [influence, height]
	var piece := _piece(_definition(Footprint.Shape.PAIR, criteria, projection), _state())
	assert_eq(_judge(piece, Vector2i.ZERO, 0).failing_requirements.size(), 2)


func _shrine(state: RealmState) -> BoardPiece:
	var projection := InfluenceProjectionSpec.new()
	projection.from_vessel = true
	var criteria: Array[PlacementCriterion] = [_needs_forest(1)]
	return _piece(
		_definition(Footprint.Shape.SINGLE, criteria, projection, VesselSpec.new()), state
	)


# https://github.com/snackpackgames/cosmicparade/issues/134
func test_a_fed_vessels_own_zone_counts_toward_its_own_criteria() -> void:
	var shrine := _shrine(_state())
	var fruit := Fruit.new()
	fruit.domain = Domain.Kind.FOREST
	shrine.vessel().accept_offering(fruit)
	assert_true(_judge(shrine, Vector2i.ZERO, 0).allowed, "its own Forest satisfies it")


# https://github.com/snackpackgames/cosmicparade/issues/75
func test_an_empty_vessel_contributes_nothing_to_its_own_criteria() -> void:
	assert_false(_judge(_shrine(_state()), Vector2i.ZERO, 0).allowed, "nothing projected")


func test_its_requirements_are_the_criteria_it_was_given() -> void:
	var criteria: Array[PlacementCriterion] = [_needs_forest(1)]
	var piece := _piece(_definition(Footprint.Shape.SINGLE), _state())
	var rule := SitingRule.new(_state(), criteria, piece)
	assert_eq(rule.requirements(), [criteria[0]] as Array[CarryRequirement])
