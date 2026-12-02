extends GutTest
## A board piece carried: lift, commit and restore through its own carriable, asserted on the
## state. Its own file rather than more cases in `test_board_piece.gd`: the subject is the piece's
## answer to its carriable's signals, which is what replaced the carried-piece adapter, and it
## keeps `test_board_piece.gd` under the public-method cap in `.gdlintrc`.


func _state() -> RealmState:
	return RealmState.new(RealmGeometry.new())


func _fruit(domain: Domain.Kind) -> Fruit:
	var fruit := Fruit.new()
	fruit.domain = domain
	return fruit


func _definition(
	shape: Footprint.Shape, projection: InfluenceProjectionSpec = null, vessel: VesselSpec = null
) -> PieceDefinition:
	var carriable := CarriableSpec.new()
	carriable.shape = shape
	var definition := PieceDefinition.new()
	definition.carriable = carriable
	definition.projection = projection
	definition.vessel = vessel
	return definition


func _projection(domain: Domain.Kind, reach: int, from_vessel := false) -> InfluenceProjectionSpec:
	var projection := InfluenceProjectionSpec.new()
	projection.domain = domain
	projection.reach = reach
	projection.from_vessel = from_vessel
	return projection


func _shrine_definition() -> PieceDefinition:
	return _definition(
		Footprint.Shape.SINGLE, _projection(Domain.Kind.FOREST, 2, true), VesselSpec.new()
	)


func _bench_definition() -> PieceDefinition:
	var definition := _definition(Footprint.Shape.STRAIGHT, _projection(Domain.Kind.FOREST, 1))
	definition.carriable.anchor = Vector2i(1, 0)
	return definition


func _stool_definition() -> PieceDefinition:
	return _definition(Footprint.Shape.SINGLE, _projection(Domain.Kind.FOREST, 1))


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



func test_the_grabbed_hex_stays_under_the_target() -> void:
	var piece := _piece(_bench_definition())
	piece.carriable().grab_offset = Vector2i(1, 0)
	for orientation in 6:
		var hexes := piece.carriable().hexes_at(Vector2i(1, -1), orientation)
		assert_true(hexes.has(Vector2i(1, -1)), "orientation %d" % orientation)


func test_furniture_always_offers_six_orientations() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/56 -- the art has a
	# facing even where the footprint has no asymmetry.
	assert_eq(_piece(_stool_definition()).carriable().orientation_count, 6)


# Review Focus 4: "unplaced" is derived from having no hexes, and from nothing else.
func test_a_piece_from_inventory_has_no_hexes_and_stands_wherever_it_is_aimed() -> void:
	var piece := _piece(_stool_definition())
	assert_false(piece.stands_on_the_board())
	assert_eq(piece.carriable().hexes_at(Vector2i(1, 0), 0), _at(Vector2i(1, 0)))


func test_a_piece_lifted_from_the_board_keeps_its_own_orientation() -> void:
	var piece := _placed(_stool_definition(), _state(), _at(Vector2i.ZERO), 5)
	piece.carriable().lift()
	assert_eq(piece.orientation, 5, "what the realm hands the carry as its own")


func test_lifting_a_piece_from_the_board_vacates_its_hexes() -> void:
	var state := _state()
	var piece := _placed(_stool_definition(), state, _at(Vector2i.ZERO))
	piece.carriable().lift()
	assert_null(state.occupant_at(Vector2i.ZERO))
	assert_eq(state.zones().size(), 0, "its influence is gone for the whole carry")


func test_lifting_a_piece_from_inventory_leaves_the_board_alone() -> void:
	var state := _state()
	_placed(_stool_definition(), state, _at(Vector2i.ZERO))
	_piece(_stool_definition(), state).carriable().lift()
	assert_eq(state.placements.size(), 1, "it stands nowhere, so there is nothing to leave")


func test_restoring_puts_a_lifted_piece_back_at_its_original_pose() -> void:
	var state := _state()
	var piece := _placed(_stool_definition(), state, _at(Vector2i.ZERO), 3)
	piece.carriable().lift()
	piece.carriable().restore()
	assert_eq(state.occupant_at(Vector2i.ZERO), piece)
	assert_eq(state.occupant_at(Vector2i.ZERO).orientation, 3)


func test_restoring_a_lift_from_inventory_writes_nothing_to_the_board() -> void:
	var state := _state()
	var piece := _piece(_stool_definition(), state)
	piece.carriable().lift()
	piece.carriable().restore()
	assert_eq(state.placements.size(), 0, "a piece with no hexes was never on the board")


func test_committing_places_the_very_piece_that_was_carried() -> void:
	var state := _state()
	var piece := _piece(_stool_definition(), state)
	piece.carriable().lift()
	piece.carriable().commit(Vector2i(1, 0), 4)
	assert_eq(state.placements.size(), 1)
	assert_eq(state.placements[0], piece, "one node, not a copy")
	assert_eq(state.occupant_at(Vector2i(1, 0)).orientation, 4)


func test_holding_never_moves_the_piece_and_only_a_commit_does() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/131 -- the load-bearing
	# constraint: aiming leaves the lifted pose written on the piece, which is why a cancel
	# restores the piece instead of silently moving it.
	var state := _state()
	var piece := _placed(_stool_definition(), state, _at(Vector2i.ZERO), 3)
	piece.carriable().lift()
	piece.carriable().hold(_at(Vector2i(1, 0)), CarryVerdict.new(true))
	assert_eq(piece.orientation, 3, "held elsewhere, the pose is untouched")
	assert_eq(piece.hexes, _at(Vector2i.ZERO))
	piece.carriable().commit(Vector2i(1, 0), 4)
	assert_eq(state.occupant_at(Vector2i(1, 0)), piece, "the same node stands there now")
	assert_eq(piece.orientation, 4)


func test_a_piece_that_projects_nothing_is_judged_without_a_zone() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/77 -- the Altar projects
	# nothing, so there is no candidate zone to judge it against. Not a refusal.
	var piece := _piece(_definition(Footprint.Shape.SINGLE))
	assert_true(piece.carriable().verdict_at(Vector2i.ZERO, 0).allowed)


func test_carrying_a_piece_that_projects_nothing_aims_a_null_zone() -> void:
	var piece := _piece(_definition(Footprint.Shape.SINGLE))
	assert_null(piece.zone_over(piece.carriable().hexes_at(Vector2i.ZERO, 0)))


func test_the_aimed_zone_grows_from_the_hexes_it_would_occupy() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/77 -- the zone follows the
	# candidate footprint, not the hexes the piece stands on: a piece from inventory stands on
	# none, and its three-hex bench still reaches thirteen.
	var piece := _piece(_bench_definition())
	piece.carriable().grab_offset = Vector2i(1, 0)
	assert_eq(piece.zone_over(piece.carriable().hexes_at(Vector2i.ZERO, 0)).hex_count(), 13)


func test_moving_a_fed_shrine_does_not_empty_its_vessel() -> void:
	# Rearranging is free (adr/0009), so a vessel must not empty itself because the player
	# shifted the shrine one hex.
	# https://github.com/snackpackgames/cosmicparade/issues/75
	var state := _state()
	var shrine := _placed(_shrine_definition(), state, _at(Vector2i.ZERO))
	shrine.vessel().accept_offering(_fruit(Domain.Kind.WETLAND))
	shrine.carriable().lift()
	shrine.carriable().commit(Vector2i(1, 0), 0)
	assert_eq(state.shrine_zones().size(), 1, "it is still projecting")
	assert_eq(state.shrine_zones()[0].domain, Domain.Kind.WETLAND)
	assert_true(state.shrine_zones()[0].covers(Vector2i(1, 0)), "from where it now stands")


# Review Focus 1: a move is a pose change on the same node, so the vessel and what it holds are
# the very objects they were.
func test_moving_a_fed_shrine_is_the_same_node_and_keeps_its_offering() -> void:
	var state := _state()
	var shrine := _placed(_shrine_definition(), state, _at(Vector2i.ZERO))
	var fruit := _fruit(Domain.Kind.FLAME)
	shrine.vessel().accept_offering(fruit)
	var vessel := shrine.vessel()
	shrine.carriable().lift()
	shrine.carriable().commit(Vector2i(2, 0), 0)
	assert_eq(state.occupant_at(Vector2i(2, 0)), shrine, "the node that was lifted")
	assert_eq(shrine.vessel(), vessel, "the same vessel")
	assert_eq(shrine.vessel().offering, fruit, "holding the same offering")
	assert_eq(shrine.zone().domain, Domain.Kind.FLAME)
