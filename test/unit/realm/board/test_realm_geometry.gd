extends GutTest
## The board: a core radius plus an ordered set of placed wings.
## https://github.com/snackpackgames/cosmicparade/issues/53

const DISC_PATH := "res://data/realm/wing_shape/disc.tres"
# Both are legal disc anchors against a radius-5 core; see test_carried_wing.gd.
const _HOME_ANCHOR := Vector2i(7, -1)
const _NEW_ANCHOR := Vector2i(1, 6)
const _FAR_AWAY := Vector2i(20, 0)


func test_a_fresh_realm_is_a_radius_three_hexagon_of_thirty_seven_spaces() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/50
	var geometry := RealmGeometry.new()
	assert_eq(geometry.core_radius, 3)
	assert_eq(geometry.hexes().size(), 37)
	assert_true(geometry.has_hex(Vector2i.ZERO))
	assert_false(geometry.has_hex(Vector2i(4, 0)))


func test_the_first_two_swells_add_rings_and_the_third_adds_none() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/53
	var geometry := RealmGeometry.new()
	assert_eq(geometry.swell().size(), 24)
	assert_eq(geometry.hexes().size(), 61)
	assert_eq(geometry.swell().size(), 30)
	assert_eq(geometry.hexes().size(), 91)
	assert_eq(geometry.core_radius, RealmGeometry.CORE_MAX_RADIUS)
	assert_eq(geometry.swell(), [] as Array[Vector2i], "the core never grows again")
	assert_eq(geometry.hexes().size(), 91)


func test_the_origin_never_moves() -> void:
	var geometry := RealmGeometry.new()
	geometry.swell()
	assert_true(geometry.has_hex(Vector2i.ZERO))
	assert_true(geometry.has_hex(Vector2i(3, 0)), "ring 3 is still ring 3")


func test_a_wing_must_share_an_edge_with_the_board() -> void:
	var geometry := RealmGeometry.new()
	var disc: WingShape = load(DISC_PATH)
	assert_false(geometry.can_attach(disc, 0, Vector2i(20, 0)), "nowhere near the board")
	assert_true(geometry.can_attach(disc, 0, Vector2i(5, -1)), "edge-adjacent to ring 3")


func test_a_wing_may_not_overlap_the_board() -> void:
	var geometry := RealmGeometry.new()
	var disc: WingShape = load(DISC_PATH)
	assert_false(geometry.can_attach(disc, 0, Vector2i.ZERO))


func test_attaching_a_wing_adds_exactly_its_hexes() -> void:
	var geometry := RealmGeometry.new()
	var disc: WingShape = load(DISC_PATH)
	assert_eq(geometry.attach(disc, 0, Vector2i(5, -1)).size(), 7)
	assert_eq(geometry.hexes().size(), 44)
	assert_true(geometry.has_hex(Vector2i(5, -1)))


func test_wings_may_chain_off_another_wing() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/53
	var geometry := RealmGeometry.new()
	var disc: WingShape = load(DISC_PATH)
	geometry.attach(disc, 0, Vector2i(5, -1))
	assert_true(geometry.can_attach(disc, 0, Vector2i(8, -2)))


func test_no_rule_knows_a_hex_is_on_a_wing() -> void:
	# wing_index_at exists for lifting a wing and for nothing else.
	var geometry := RealmGeometry.new()
	geometry.attach(load(DISC_PATH), 0, Vector2i(5, -1))
	assert_eq(geometry.wing_index_at(Vector2i.ZERO), -1)
	assert_eq(geometry.wing_index_at(Vector2i(5, -1)), 0)


func test_an_edge_hex_is_a_board_hex_with_an_absent_neighbour() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/55
	var geometry := RealmGeometry.new()
	assert_true(geometry.is_edge_hex(Vector2i(3, 0)))
	assert_false(geometry.is_edge_hex(Vector2i.ZERO))
	assert_false(geometry.is_edge_hex(Vector2i(9, 9)), "off the board is not an edge hex")


func test_attaching_a_wing_rewrites_the_boards_edge() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/53 — the edge is
	# irregular and mutable. #55 accepts the drift because criteria are a gate
	# checked once and never re-checked.
	var geometry := RealmGeometry.new()
	var disc: WingShape = load(DISC_PATH)
	assert_false(geometry.has_hex(Vector2i(4, -1)), "void before the Swell")
	geometry.attach(disc, 0, Vector2i(5, -1))
	assert_true(geometry.is_edge_hex(Vector2i(4, -1)), "board now, and on the new rim")
	assert_true(geometry.is_edge_hex(Vector2i(3, -1)), "a core hex keeps an absent neighbour")


func test_lifting_a_wing_removes_exactly_its_hexes() -> void:
	var geometry := RealmGeometry.new()
	geometry.attach(load(DISC_PATH), 0, Vector2i(5, -1))
	assert_eq(geometry.lift_wing(0).size(), 7)
	assert_eq(geometry.hexes().size(), 37)
	assert_eq(geometry.wings.size(), 0)


# Review Focus 3: wings chain, so a lift can orphan one.
func test_lifting_a_wing_another_wing_hangs_off_is_refused() -> void:
	var geometry := RealmGeometry.new()
	var disc: WingShape = load(DISC_PATH)
	geometry.attach(disc, 0, Vector2i(5, -1))
	geometry.attach(disc, 0, Vector2i(8, -2))
	assert_false(geometry.can_lift_wing(0), "it carries the second wing's only edge")
	assert_eq(geometry.lift_wing(0), [] as Array[Vector2i], "and the lift does nothing")
	assert_eq(geometry.hexes().size(), 51)
	assert_true(geometry.can_lift_wing(1), "the outer wing comes off freely")


func _geometry_with_a_wing() -> RealmGeometry:
	var geometry := RealmGeometry.new()
	geometry.swell()
	geometry.swell()
	geometry.attach(load(DISC_PATH), 0, _HOME_ANCHOR)
	return geometry


func test_a_lifted_wing_is_parked_rather_than_destroyed() -> void:
	var geometry := _geometry_with_a_wing()
	var wing := geometry.wings[0]
	geometry.lift_wing(0)
	assert_eq(geometry.carried, wing, "the same object, so a node can be keyed to it")
	assert_false(geometry.wings.has(wing), "but it is off the board")
	assert_false(geometry.has_hex(wing.hexes()[0]), "and its hexes are gone")


func test_reattaching_puts_the_same_wing_back() -> void:
	var geometry := _geometry_with_a_wing()
	var wing := geometry.wings[0]
	geometry.lift_wing(0)
	assert_false(geometry.reattach(wing.steps, _NEW_ANCHOR).is_empty(), "the siting is legal")
	assert_eq(geometry.wings[-1], wing, "the identical object came back")
	assert_eq(wing.anchor, _NEW_ANCHOR, "re-anchored rather than rebuilt")
	assert_null(geometry.carried, "and the slot is empty again")


func test_an_illegal_reattach_keeps_the_wing_in_hand() -> void:
	var geometry := _geometry_with_a_wing()
	var wing := geometry.wings[0]
	geometry.lift_wing(0)
	assert_true(geometry.reattach(wing.steps, _FAR_AWAY).is_empty(), "shares no edge")
	assert_eq(geometry.carried, wing, "a refused siting drops nothing on the floor")
	assert_eq(wing.anchor, _HOME_ANCHOR, "and does not move it")


func test_reattaching_with_nothing_in_hand_does_nothing() -> void:
	var geometry := _geometry_with_a_wing()
	assert_true(geometry.reattach(0, _NEW_ANCHOR).is_empty())
