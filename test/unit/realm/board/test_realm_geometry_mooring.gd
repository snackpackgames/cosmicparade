extends GutTest
## The Shipyard Mooring's pier in the board's geometry: sited root-hex-only, never touched by a
## wing, and pushed out along its stem by a ring Swell.
## https://github.com/snackpackgames/cosmicparade/issues/242

const PIER := "res://data/realm/wing_shape/mooring_pier.tres"
const DISC := "res://data/realm/wing_shape/disc.tres"
const START_HEXES: Array[Vector2i] = [
	Vector2i(4, -2), Vector2i(5, -3), Vector2i(6, -4), Vector2i(6, -5), Vector2i(7, -4)]


func _moored() -> RealmGeometry:
	var geometry := RealmGeometry.new()
	geometry.moor(load(PIER), RealmGeometry.MOORING_START_STEPS,
			RealmGeometry.MOORING_START_ANCHOR)
	return geometry


func test_a_fresh_geometry_has_no_pier() -> void:
	var geometry := RealmGeometry.new()
	assert_null(geometry.mooring)
	assert_eq(geometry.mooring_hexes(), [] as Array[Vector2i])
	assert_eq(geometry.hexes().size(), 37)


func test_the_start_site_is_legal_and_adds_five_hexes() -> void:
	var geometry := RealmGeometry.new()
	var added := geometry.moor(load(PIER), RealmGeometry.MOORING_START_STEPS,
			RealmGeometry.MOORING_START_ANCHOR)
	assert_eq_deep(added, START_HEXES)
	assert_eq(geometry.hexes().size(), 42)
	for hex in START_HEXES:
		assert_true(geometry.has_hex(hex), "%s is board" % hex)
	assert_eq(geometry.wings.size(), 0, "the pier is not one of Swell's wings")
	assert_eq(geometry.wing_index_at(Vector2i(5, -3)), -1)
	assert_eq(geometry.stem_direction(), Vector2i(1, -1))


func test_a_pier_whose_stem_touches_the_board_is_refused() -> void:
	var geometry := RealmGeometry.new()
	var added := geometry.moor(load(PIER), 4, RealmGeometry.MOORING_START_ANCHOR)
	assert_eq(added, [] as Array[Vector2i])
	assert_null(geometry.mooring)
	assert_eq(geometry.hexes().size(), 37)


func test_a_pier_off_the_board_is_refused() -> void:
	var geometry := RealmGeometry.new()
	assert_eq(geometry.moor(load(PIER), 1, Vector2i(9, 0)), [] as Array[Vector2i])
	assert_null(geometry.mooring)


func test_the_moored_pier_judges_its_own_site_legal() -> void:
	var geometry := _moored()
	assert_true(geometry.can_moor(RealmGeometry.MOORING_START_STEPS,
			RealmGeometry.MOORING_START_ANCHOR), "the pier's own hexes are not board to it")
	assert_false(geometry.can_moor(4, RealmGeometry.MOORING_START_ANCHOR))


func test_no_wing_may_touch_the_pier() -> void:
	var disc: WingShape = load(DISC)
	assert_true(RealmGeometry.new().can_attach(disc, 0, Vector2i(5, -1)),
			"legal with no pier, through (4, -1) against (3, -1)")
	var geometry := _moored()
	assert_false(geometry.can_attach(disc, 0, Vector2i(5, -1)),
			"its hex (5, -2) touches the pier at (4, -2) and (5, -3)")
	assert_eq(geometry.attach(disc, 0, Vector2i(5, -1)), [] as Array[Vector2i])


func test_the_wing_under_the_pier_cannot_be_lifted() -> void:
	var geometry := _moored()
	geometry.swell()
	geometry.swell()
	var disc: WingShape = load(DISC)
	var wing_anchor := Vector2i(-7, 1)
	assert_true(geometry.can_attach(disc, 0, wing_anchor), "west of the radius-5 core")
	geometry.attach(disc, 0, wing_anchor)
	geometry.lift_mooring()
	assert_true(geometry.can_lift_wing(0), "nothing hangs off the wing while the pier is in hand")
	var pier_anchor := Vector2i(-9, 1)
	assert_true(geometry.can_moor(4, pier_anchor), "rooted on the disc at (-8, 1), stem west")
	assert_eq(geometry.remoor(4, pier_anchor).size(), 5)
	assert_false(geometry.can_lift_wing(0))
	assert_eq(geometry.lift_wing(0), [] as Array[Vector2i])
	assert_eq(geometry.wings.size(), 1, "nothing moved")
	assert_eq(geometry.mooring.anchor, pier_anchor)


func test_a_ring_swell_pushes_the_pier_out_along_its_stem() -> void:
	var geometry := _moored()
	geometry.swell()
	assert_eq(geometry.mooring.anchor, Vector2i(5, -3))
	assert_true(geometry.can_moor(geometry.mooring.steps, geometry.mooring.anchor))
	assert_true(geometry.has_hex(Vector2i(4, -2)), "the old root is core now")
	assert_eq(geometry.hexes().size(), 61 + 5)
	geometry.swell()
	assert_eq(geometry.mooring.anchor, Vector2i(6, -4))
	assert_true(geometry.can_moor(geometry.mooring.steps, geometry.mooring.anchor))
	assert_eq(geometry.hexes().size(), 91 + 5)


func test_lifting_and_remooring_moves_the_pier() -> void:
	var geometry := _moored()
	var removed := geometry.lift_mooring()
	assert_eq_deep(removed, START_HEXES)
	assert_true(geometry.mooring_in_hand)
	assert_eq(geometry.mooring_hexes(), [] as Array[Vector2i])
	assert_false(geometry.has_hex(Vector2i(4, -2)))
	assert_eq(geometry.hexes().size(), 37)
	var west := Vector2i(-4, 2)
	assert_true(geometry.can_moor(4, west))
	var added := geometry.remoor(4, west)
	assert_eq_deep(added, [
		Vector2i(-4, 2), Vector2i(-5, 2), Vector2i(-6, 2), Vector2i(-7, 3), Vector2i(-6, 1),
	] as Array[Vector2i])
	assert_false(geometry.mooring_in_hand)
	assert_eq(geometry.stem_direction(), Vector2i(-1, 0))
	assert_true(geometry.has_hex(west))
	assert_false(geometry.has_hex(Vector2i(4, -2)))


func test_an_illegal_remoor_leaves_it_in_hand() -> void:
	var geometry := _moored()
	geometry.lift_mooring()
	assert_eq(geometry.remoor(4, RealmGeometry.MOORING_START_ANCHOR), [] as Array[Vector2i])
	assert_true(geometry.mooring_in_hand)
	assert_eq(geometry.mooring.anchor, RealmGeometry.MOORING_START_ANCHOR, "unmoved")
	assert_eq(geometry.mooring.steps, RealmGeometry.MOORING_START_STEPS)
	assert_eq(geometry.hexes().size(), 37)


func test_a_pier_in_hand_is_not_pushed_by_a_swell() -> void:
	var geometry := _moored()
	geometry.lift_mooring()
	geometry.swell()
	assert_eq(geometry.mooring.anchor, RealmGeometry.MOORING_START_ANCHOR)
	assert_eq(geometry.hexes().size(), 61)
