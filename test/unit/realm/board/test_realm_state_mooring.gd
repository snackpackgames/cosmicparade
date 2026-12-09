extends GutTest
## The Mooring's fixture keeps every pier hex clear through occupancy, the one rule that keeps any
## two pieces apart (adr/0018).

const PIER := preload("res://data/realm/wing_shape/mooring_pier.tres")
const FIXTURE := preload("res://data/realm/mooring/mooring_fixture.tres")
const ALTAR := preload("res://data/realm/altar/altar.tres")
const START_HEXES: Array[Vector2i] = [
	Vector2i(2, -4), Vector2i(2, -5), Vector2i(2, -6), Vector2i(1, -6), Vector2i(3, -7)
]


func _moored() -> RealmState:
	var state := RealmState.new(RealmGeometry.new())
	autofree(state.place_mooring(PIER, FIXTURE))
	return state


func test_the_fixture_occupies_every_pier_hex() -> void:
	var state := _moored()
	assert_not_null(state.mooring_fixture)
	for hex in START_HEXES:
		assert_eq(state.occupant_at(hex), state.mooring_fixture, "on %s" % hex)
	assert_eq(state.mooring_fixture.orientation, RealmGeometry.MOORING_START_STEPS)


func test_the_fixture_is_not_the_altar() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var altar: BoardPiece = autofree(state.place_altar(ALTAR))
	var before := state.altar_hexes()
	autofree(state.place_mooring(PIER, FIXTURE))
	assert_eq(state.altar_hexes(), before)
	assert_eq(state.occupant_at(Vector2i.ZERO), altar)


func test_the_fixture_offers_parade_bags_and_move() -> void:
	var state := _moored()
	assert_eq(state.mooring_fixture.actions(), [&"parade", &"bags", &"move"] as Array[StringName])


func test_the_fixture_cannot_be_carried_or_projects_anything() -> void:
	var state := _moored()
	assert_null(state.mooring_fixture.carriable())
	assert_null(state.mooring_fixture.zone())
	assert_eq(state.zones().size(), 0)


func test_following_a_moved_pier_moves_the_fixture() -> void:
	var state := _moored()
	state.geometry.lift_mooring()
	state.geometry.remoor(4, Vector2i(-4, 2))
	state.follow_mooring()
	assert_null(state.occupant_at(Vector2i(2, -4)))
	assert_eq(state.occupant_at(Vector2i(-4, 2)), state.mooring_fixture)
	assert_eq(state.mooring_fixture.orientation, 4)
	assert_eq(state.placements.count(state.mooring_fixture), 1, "placed once, never twice")


func test_a_pier_in_hand_leaves_the_fixture_off_the_board() -> void:
	var state := _moored()
	state.geometry.lift_mooring()
	state.follow_mooring()
	assert_false(state.placements.has(state.mooring_fixture))
	for hex in START_HEXES:
		assert_null(state.occupant_at(hex))
