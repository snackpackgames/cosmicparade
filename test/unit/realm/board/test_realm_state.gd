extends GutTest
## The committed board: the placements on it, and the zones recomputed from them.


func _stool() -> Furniture:
	return load("res://data/realm/furniture/mushroom_stool.tres")


func _bench() -> Furniture:
	return load("res://data/realm/furniture/fern_bench.tres")


# A piece posed on `hexes` but not yet placed: the state indexes it, the test frees it.
func _posed(
	definition: PieceDefinition, orientation: int, hexes: Array[Vector2i]
) -> BoardPiece:
	var piece: BoardPiece = autofree(BoardPiece.create(definition, _state()))
	piece.set_pose(orientation, hexes)
	return piece


func _stool_at(hex: Vector2i) -> BoardPiece:
	return _posed(_stool(), 0, [hex] as Array[Vector2i])


func _bench_at(hex: Vector2i, orientation: int) -> BoardPiece:
	return _posed(
		_bench(), orientation,
		Footprint.occupied(Footprint.Shape.STRAIGHT, orientation, hex, Vector2i(1, 0))
	)


func _fruit(domain: Domain.Kind) -> Fruit:
	var fruit := Fruit.new()
	fruit.fruit_name = "test fruit"
	fruit.domain = domain
	return fruit


func _shrine() -> Shrine:
	var shrine := Shrine.new()
	shrine.piece_name = "test shrine"
	shrine.carriable = CarriableSpec.new()
	var projection := InfluenceProjectionSpec.new()
	projection.from_vessel = true
	projection.reach = 2
	shrine.projection = projection
	shrine.vessel = VesselSpec.new()
	return shrine


func _piece(domain: Domain.Kind, radius: int) -> Furniture:
	var piece := Furniture.new()
	piece.piece_name = "test piece"
	piece.carriable = CarriableSpec.new()
	var projection := InfluenceProjectionSpec.new()
	projection.domain = domain
	projection.reach = radius
	piece.projection = projection
	return piece


func _state() -> RealmState:
	return RealmState.new(RealmGeometry.new())


func _furniture_at(hex: Vector2i) -> BoardPiece:
	return _posed(_piece(Domain.Kind.FOREST, 1), 0, [hex] as Array[Vector2i])


# Places a fed shrine at `hex` and returns it.
func _place_shrine(state: RealmState, hex: Vector2i, domain: Domain.Kind) -> BoardPiece:
	var shrine := _posed(_shrine(), 0, [hex] as Array[Vector2i])
	shrine.vessel().accept_offering(_fruit(domain))
	state.place(shrine)
	return shrine


func test_a_fresh_realm_has_no_placements_and_no_zones() -> void:
	var state := RealmState.new(RealmGeometry.new())
	assert_eq(state.placements.size(), 0)
	assert_eq(state.zones().size(), 0)


func test_zones_are_recomputed_from_the_placements_every_call() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/59 — never stored.
	var state := RealmState.new(RealmGeometry.new())
	var placement := _stool_at(Vector2i.ZERO)
	state.place(placement)
	assert_eq(state.zones().size(), 1)
	state.remove(placement)
	assert_eq(state.zones().size(), 0)


func test_every_hex_of_a_footprint_is_occupied() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var bench := _bench_at(Vector2i.ZERO, 0)
	state.place(bench)
	for hex: Vector2i in bench.hexes:
		assert_eq(state.occupant_at(hex), bench, "%s" % hex)
	assert_null(state.occupant_at(Vector2i(0, 2)))


func test_placements_within_finds_only_pieces_wholly_inside_the_hexes() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var bench := _bench_at(Vector2i.ZERO, 0)
	state.place(bench)
	assert_eq(state.placements_within(bench.hexes), [bench])
	assert_eq(state.placements_within([Vector2i.ZERO] as Array[Vector2i]), [])


func test_placements_touching_finds_a_piece_overlapping_the_hexes_at_all() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var bench := _bench_at(Vector2i.ZERO, 0)
	state.place(bench)
	assert_eq(state.placements_touching([Vector2i.ZERO] as Array[Vector2i]), [bench])


func test_shrine_zones_are_only_the_shrines_and_only_the_fed_ones() -> void:
	var state := _state()
	_place_shrine(state, Vector2i(-2, 0), Domain.Kind.FOREST)
	state.place(_posed(_shrine(), 0, [Vector2i(2, 0)] as Array[Vector2i]))
	state.place(_furniture_at(Vector2i(0, 2)))
	assert_eq(state.zones().size(), 2)
	assert_eq(state.shrine_zones().size(), 1)


func test_emptying_a_vessel_drops_the_ground_and_leaves_the_piece_standing() -> void:
	# Review Focus 5. https://github.com/snackpackgames/cosmicparade/issues/38 — removal
	# lowers ground immediately; https://github.com/snackpackgames/cosmicparade/issues/55
	# — criteria are never re-checked, so nothing is displaced.
	var state := _state()
	var shrine := _place_shrine(state, Vector2i(1, 0), Domain.Kind.FOREST)
	state.place(_furniture_at(Vector2i.ZERO))
	assert_eq(Elevation.depth_at(Vector2i.ZERO, state.zones()), 1)

	shrine.vessel().empty()

	assert_eq(Elevation.depth_at(Vector2i.ZERO, state.zones()), 0)
	assert_eq(state.placements.size(), 2)
	assert_not_null(state.occupant_at(Vector2i.ZERO))


func test_a_new_realm_has_room_for_two_shrines() -> void:
	var state := _state()
	assert_eq(state.shrine_capacity, 2)
	assert_eq(state.shrine_room(), 2)


func test_placing_a_shrine_takes_up_room() -> void:
	var state := _state()
	_place_shrine(state, Vector2i(-2, 0), Domain.Kind.FOREST)
	assert_eq(state.shrine_room(), 1)


func test_furniture_takes_no_shrine_room() -> void:
	var state := _state()
	state.place(_furniture_at(Vector2i(0, 2)))
	assert_eq(state.shrine_room(), 2)


func test_shrines_standing_counts_placed_vessels() -> void:
	var state := _state()
	_place_shrine(state, Vector2i(-2, 0), Domain.Kind.FOREST)
	assert_eq(state.shrines_standing(), 1)
	assert_eq(state.shrine_room(), 1)


func test_shrine_placements_are_only_the_shrines() -> void:
	var state := _state()
	_place_shrine(state, Vector2i(-2, 0), Domain.Kind.FOREST)
	state.place(_stool_at(Vector2i(0, 2)))
	assert_eq(state.vessel_placements().size(), 1)
	assert_eq(state.placements.size(), 2)


func test_lifting_a_shrine_off_the_board_frees_its_room() -> void:
	# Room is derived, so there is nothing to desynchronise: capacity limits what stands.
	var state := _state()
	var shrine := _place_shrine(state, Vector2i(-2, 0), Domain.Kind.FOREST)
	state.remove(shrine)
	assert_eq(state.shrine_room(), 2)


func _altar() -> Altar:
	var altar := Altar.new()
	altar.piece_name = "test altar"
	altar.reading = InfluenceReadingSpec.new()
	altar.carriable = CarriableSpec.new()
	altar.carriable.shape = Footprint.Shape.TRIANGLE
	altar.carriable.criteria = [LevelFootprintCriterion.new()] as Array[PlacementCriterion]
	return altar


# The state indexes the Altar and does not parent it, so the test frees it.
func _place_altar(state: RealmState) -> BoardPiece:
	return autofree(state.place_altar(_altar()))


func test_a_new_realm_stands_its_altar_on_the_origin() -> void:
	var state := _state()
	var altar := _place_altar(state)
	assert_eq(state.placements, [altar] as Array[BoardPiece], "it returns the piece it placed")
	for hex: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, -1)]:
		assert_not_null(state.occupant_at(hex))
	assert_eq(state.altar_hexes().size(), 3)


func test_the_altar_contributes_no_zone() -> void:
	var state := _state()
	_place_altar(state)
	assert_eq(state.zones().size(), 0)


func _disc() -> WingShape:
	return load("res://data/realm/wing_shape/disc.tres")


## A radius-5 core with a disc wing anchored at (7, -1), the wing's index 0.
func _state_with_a_wing() -> RealmState:
	var state := _state()
	state.geometry.swell()
	state.geometry.swell()
	assert_false(state.geometry.attach(_disc(), 0, Vector2i(7, -1)).is_empty())
	return state


# How many of `hexes` stand on the wing at `wing_index`.
func _on_wing(state: RealmState, wing_index: int, hexes: Array[Vector2i]) -> int:
	var wing_hexes := state.geometry.wings[wing_index].hexes()
	var count := 0
	for hex in hexes:
		if wing_hexes.has(hex):
			count += 1
	return count


func test_a_wing_carrying_the_whole_altar_can_still_be_lifted() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/53 relocates a wing with its
	# contents; an Altar wholly aboard travels.
	var state := _state_with_a_wing()
	var aboard := Footprint.occupied(
		Footprint.Shape.TRIANGLE, 0, Vector2i(7, -1), Vector2i.ZERO
	)
	assert_eq(_on_wing(state, 0, aboard), aboard.size(), "every hex of it is on the wing")
	state.place(_posed(_altar(), 0, aboard))
	assert_false(state.altar_straddles_wing(0))


func test_an_altar_nowhere_near_the_wing_leaves_it_liftable() -> void:
	var state := _state_with_a_wing()
	_place_altar(state)
	assert_eq(_on_wing(state, 0, state.altar_hexes()), 0)
	assert_false(state.altar_straddles_wing(0))


func test_an_altar_across_the_seam_pins_the_wing() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/77 -- the straddling path
	# returns furniture to the player, and the Altar has nowhere to be returned to.
	var state := _state_with_a_wing()
	# The triangle-three laid from (5, 0) reaches (6, 0) and (6, -1) on the wing's near edge
	# and keeps (5, 0) on the core rim.
	var across := Footprint.occupied(
		Footprint.Shape.TRIANGLE, 0, Vector2i(5, 0), Vector2i.ZERO
	)
	var aboard := _on_wing(state, 0, across)
	assert_gt(aboard, 0, "at least one hex on the wing")
	assert_lt(aboard, across.size(), "and at least one off it")

	state.place(_posed(_altar(), 0, across))

	assert_true(state.altar_straddles_wing(0))


func test_a_realm_with_no_altar_standing_pins_nothing() -> void:
	var state := _state_with_a_wing()
	assert_false(state.altar_straddles_wing(0))
	assert_false(state.altar_straddles_wing(-1))
	assert_false(state.altar_straddles_wing(1))


func test_a_removed_shrine_frees_its_room() -> void:
	# Room is derived from what stands, so removal is the whole of it. The shrine itself
	# returns to the Storeroom through the realm (#325).
	var state := _state()
	var shrine := _place_shrine(state, Vector2i(-2, 0), Domain.Kind.FOREST)
	assert_eq(state.shrine_room(), 1)

	state.remove(shrine)

	assert_eq(state.shrine_room(), 2)
	assert_null(state.occupant_at(Vector2i(-2, 0)))


func test_the_altars_hexes_are_its_footprint_once_it_stands() -> void:
	var state := _state()
	_place_altar(state)
	assert_eq(state.altar_hexes().size(), 3, "a triangle-three")
	assert_true(state.altar_hexes().has(Vector2i.ZERO))


func test_the_altars_hexes_follow_it_when_it_is_relocated() -> void:
	# https://github.com/snackpackgames/cosmicparade/pull/102 -- the stored field went stale
	# here; a derived accessor holds no answer to go stale.
	var state := _state()
	_place_altar(state)
	state.remove(state.placements[0])
	var moved := Footprint.occupied(
		Footprint.Shape.TRIANGLE, 0, Vector2i(-2, 0), Vector2i.ZERO
	)
	state.place(_posed(_altar(), 0, moved))
	assert_eq(state.altar_hexes(), moved)


func test_a_realm_with_no_altar_reports_no_hexes_and_still_answers() -> void:
	var state := _state()
	assert_eq(state.altar_hexes(), [] as Array[Vector2i])
	assert_false(state.altar_straddles_wing(0), "iterating nothing is aboard nowhere")
	assert_true(state.altar_reading().is_empty(), "nothing reaches an Altar that is absent")


func test_the_state_omits_a_piece_that_projects_nothing() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/75 -- a null zone is absent
	# from the tally, not a zero entry in it.
	var bare := PieceDefinition.new()
	bare.carriable = CarriableSpec.new()
	var state := _state()
	state.place(_posed(bare, 0, [Vector2i.ZERO] as Array[Vector2i]))
	state.place(_posed(_piece(Domain.Kind.GALE, 1), 0, [Vector2i(2, 0)] as Array[Vector2i]))
	assert_eq(state.zones().size(), 1)


func test_the_altars_hexes_are_those_of_the_piece_with_a_reader() -> void:
	# Capability is having the component, looked up by name, never a type test.
	# https://github.com/snackpackgames/cosmicparade/issues/128
	var state := _state()
	state.place(_stool_at(Vector2i(-2, 0)))
	var altar := _place_altar(state)
	assert_not_null(altar.reader())
	assert_eq(state.altar_hexes(), altar.hexes)


func test_count_down_offerings_returns_the_lapsed_shrines() -> void:
	var state := _state()
	var short := _place_shrine(state, Vector2i(-2, 0), Domain.Kind.FOREST)
	var long := _place_shrine(state, Vector2i(2, 0), Domain.Kind.FLAME)
	short.vessel().accept_offering(_fruit(Domain.Kind.FOREST), 1)
	long.vessel().accept_offering(_fruit(Domain.Kind.FLAME), 2)
	assert_eq(state.count_down_offerings(), [short] as Array[BoardPiece])
	assert_false(short.vessel().holds_offering())
	assert_true(long.vessel().holds_offering())


func test_boon_zones_count_as_influence_but_not_at_the_altar() -> void:
	var state := _state()
	state.boon_zones = [
		InfluenceZone.project(Domain.Kind.FOREST, [Vector2i(1, 0)] as Array[Vector2i], 1)
	] as Array[InfluenceZone]
	assert_eq(Elevation.zone_counts(Vector2i(1, 0), state.zones()).get(Domain.Kind.FOREST, 0), 1)
	assert_eq(state.shrine_zones().size(), 0)
