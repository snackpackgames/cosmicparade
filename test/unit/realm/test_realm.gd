extends GutTest
## The realm scene: one targeted hex in, a previewed board out.

const REALM_SCENE := preload("res://realm/realm.tscn")

## Every realm scene starts with the Mooring's 5-hex pier, east of the core, and a ring Swell pushes
## it out ahead of the rim. Wing sitings here are on the west side, the mirror image of where they
## stood before the pier, so none touches it: negating a hex is turning it three steps, which is why
## a mirrored footprint's orientation is three more.
## https://github.com/snackpackgames/cosmicparade/issues/243
const PIER := 5


func _stool() -> Furniture:
	return load("res://data/realm/furniture/mushroom_stool.tres")


func _bench() -> Furniture:
	return load("res://data/realm/furniture/fern_bench.tres")


func _disc() -> WingShape:
	return load("res://data/realm/wing_shape/disc.tres")


func _shrine_piece() -> Shrine:
	return load("res://data/realm/shrine/plain_shrine.tres")


# A Forest offering, so what the Altar reads of it is named "Forest".
func _moss_plum() -> Fruit:
	return load("res://data/realm/fruit/moss_plum.tres")


# A piece standing on the realm's board, the way a commit leaves one: posed, indexed, and under
# `%Pieces` with the rest.
func _place(realm: Realm, definition: PieceDefinition, hexes: Array[Vector2i]) -> BoardPiece:
	var piece := BoardPiece.create(definition, realm.state)
	piece.set_pose(0, hexes)
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	return piece


func _fed_shrine(realm: Realm, hex: Vector2i) -> BoardPiece:
	var shrine := _place(realm, _shrine_piece(), [hex] as Array[Vector2i])
	shrine.vessel().accept_offering(_moss_plum())
	return shrine


# Redraws the ground from the committed board, which only a commit otherwise does.
func _recommit(realm: Realm) -> void:
	realm.board.zones = realm.state.zones()
	realm.board.rebuild(realm.state.geometry.hexes())


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	realm.balance.grant(30)
	return realm


# The scene stands its Altar on the origin; tests that need the origin bare take it off.
func _bare_realm() -> Realm:
	var realm := await _realm()
	realm.state.remove(realm.state.occupant_at(Vector2i.ZERO))
	return realm


## A radius-5 core with both rings paid for and 1000 adherents left, so the next Swell is a wing.
func _realm_at_the_wings() -> Realm:
	var realm := await _realm()
	realm.balance.grant(1000)
	realm.take_ring()
	realm.take_ring()
	return realm


## A radius-5 core with a disc wing anchored at (-7, 1): 98 spaces plus the pier, the wing's
## index 0.
func _wing_on_the_board() -> Realm:
	var realm := await _realm()
	realm.take_ring()
	realm.take_ring()
	realm.attach_wing(_disc())
	realm.carry.aim(Vector2i(-7, 1))
	realm.carry.place()
	await wait_frames(1)
	return realm


func _top(realm: Realm, hex: Vector2i) -> float:
	return realm.get_node("RealmBoard").hex_space(hex).top_height()

# Drawing and clearing queue-frees the prisms and posts a piece replaces; one frame lets them go
# before GUT counts orphans.
func after_each() -> void:
	await wait_process_frames(1)


func test_the_scene_boots_with_a_board_a_cursor_and_a_carry() -> void:
	var realm := await _realm()
	assert_eq(realm.state.geometry.hexes().size(), 37 + PIER)
	assert_not_null(realm.carry)
	assert_false(realm.carry.is_carrying())


func test_aiming_while_carrying_previews_the_ground_the_target_would_make() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/31
	var realm := await _realm()
	_place(realm, _stool(), [Vector2i.ZERO] as Array[Vector2i])
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(1, 0))
	assert_gt(
		_top(realm, Vector2i.ZERO), 0.0,
		"two Forest zones over the origin raise it while the piece is only targeted"
	)


func test_the_preview_resolves_on_a_refused_target_too() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/62 -- one read path.
	var realm := await _realm()
	_place(realm, _stool(), [Vector2i.ZERO] as Array[Vector2i])
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i.ZERO)
	assert_false(realm.carry.verdict().allowed, "that hex is occupied")
	assert_gt(_top(realm, Vector2i.ZERO), 0.0)


func test_cancelling_puts_the_previewed_ground_back() -> void:
	var realm := await _realm()
	_place(realm, _stool(), [Vector2i.ZERO] as Array[Vector2i])
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(1, 0))
	realm.carry.cancel()
	assert_almost_eq(_top(realm, Vector2i.ZERO), 0.0, 0.0001)


func test_cancelling_a_piece_from_inventory_returns_it() -> void:
	var realm := await _realm()
	watch_signals(realm)
	realm.lift_from_inventory(_stool())
	realm.carry.cancel()
	assert_signal_emitted(realm, "piece_returned")


func test_lifting_a_placed_piece_drops_the_ground_it_was_holding_up() -> void:
	var realm := await _realm()
	for hex: Vector2i in [Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i]:
		_place(realm, _stool(), [hex] as Array[Vector2i])
	realm._refresh_view()
	realm.board.zones = realm.state.zones()
	realm.board.rebuild(realm.state.geometry.hexes())
	assert_gt(_top(realm, Vector2i.ZERO), 0.0)
	realm.lift_under_cursor()
	assert_true(realm.carry.is_carrying())
	realm.carry.aim(Vector2i(-3, 0))
	assert_almost_eq(_top(realm, Vector2i.ZERO), 0.0, 0.0001)
	realm.carry.cancel()
	assert_gt(_top(realm, Vector2i.ZERO), 0.0, "cancel puts the ground back")


func test_placing_commits_the_piece_and_the_ground_it_raised() -> void:
	var realm := await _bare_realm()
	_place(realm, _stool(), [Vector2i.ZERO] as Array[Vector2i])
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(1, 0))
	assert_true(realm.carry.place())
	assert_eq(realm.state.placements.size(), 3, "the Mooring's fixture and the two stools")
	assert_gt(_top(realm, Vector2i.ZERO), 0.0)


func test_rotating_while_idle_over_a_piece_lifts_it_turned() -> void:
	var realm := await _realm()
	_place(realm, _stool(), [Vector2i.ZERO] as Array[Vector2i])
	realm._rotate()
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.carry.orientation, 1)


func test_rotating_while_idle_over_bare_ground_does_nothing() -> void:
	var realm := await _bare_realm()
	realm._rotate()
	assert_false(realm.carry.is_carrying())


func test_a_swell_adds_the_ring_and_its_spaces() -> void:
	var realm := await _realm()
	realm.take_ring()
	await wait_frames(1)
	assert_eq(realm.state.geometry.hexes().size(), 61 + PIER)
	assert_eq(realm.board.space_count(), 61 + PIER)


func test_a_swell_raises_ground_under_influence_that_was_spilling_into_nothing() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/59 -- the realm floods
	# into the space it just gained, with nothing newly placed.
	var realm := await _realm()
	for hex: Vector2i in [Vector2i(3, 0), Vector2i(3, -1)] as Array[Vector2i]:
		_place(realm, _stool(), [hex] as Array[Vector2i])
	realm.take_ring()
	await wait_frames(1)
	assert_gt(
		_top(realm, Vector2i(4, -1)), 0.0, "both rim pieces' zones already covered it"
	)


func test_the_realm_scene_is_still_not_the_main_scene() -> void:
	assert_eq(
		ProjectSettings.get_setting("application/run/main_scene"), "res://ui/title/title.tscn"
	)


func test_the_board_says_nothing_until_a_target_fails() -> void:
	var realm := await _bare_realm()
	realm.lift_from_inventory(_stool())
	assert_eq(realm.board.refused_hexes(), [] as Array[Vector2i])
	assert_eq(realm.requirements.lines(), [])


func test_a_refusal_marks_the_hexes_and_the_requirements_at_once() -> void:
	var realm := await _bare_realm()
	realm.lift_from_inventory(_bench())
	realm.carry.aim(Vector2i.ZERO)
	assert_eq(realm.board.refused_hexes().size(), 3)
	assert_eq(realm.requirements.failing_lines(), ["Forest >= 2"])


func test_both_channels_clear_when_the_carry_ends() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(_bench())
	realm.carry.aim(Vector2i.ZERO)
	realm.carry.cancel()
	assert_eq(realm.board.refused_hexes(), [] as Array[Vector2i])
	assert_eq(realm.requirements.lines(), [])



func test_lifting_an_unplaceable_piece_announces_the_requirement_nothing_satisfies() -> void:
	var realm := await _realm()
	watch_signals(realm)
	realm.lift_from_inventory(_bench())
	assert_signal_emitted(realm, "nothing_satisfies")
	assert_true(realm.carry.is_carrying(), "the player still gets to carry it and look")


func test_lifting_a_placeable_piece_announces_nothing() -> void:
	var realm := await _realm()
	watch_signals(realm)
	realm.lift_from_inventory(_stool())
	assert_signal_not_emitted(realm, "nothing_satisfies")


func test_attaching_a_wing_goes_through_the_same_carry() -> void:
	var realm := await _realm()
	realm.take_ring()
	realm.take_ring()
	realm.attach_wing(_disc())
	assert_true(realm.carry.is_carrying())
	realm.carry.aim(Vector2i(-7, 1))
	assert_true(realm.carry.place())
	await wait_frames(1)
	assert_eq(realm.state.geometry.hexes().size(), 98 + PIER)
	assert_eq(realm.board.space_count(), 98 + PIER)


func test_cancelling_a_wing_attachment_leaves_the_board_as_it_was() -> void:
	var realm := await _realm()
	realm.take_ring()
	realm.take_ring()
	realm.attach_wing(_disc())
	realm.carry.aim(Vector2i(-7, 1))
	realm.carry.cancel()
	await wait_frames(1)
	assert_eq(realm.state.geometry.hexes().size(), 91 + PIER)


func test_lifting_a_wing_takes_its_spaces_off_the_board_for_the_carry() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/54 -- a carried thing
	# occupies nothing, and a wing is ground, so the ground goes with it.
	var realm := await _wing_on_the_board()
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	await wait_frames(1)
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.board.space_count(), 91 + PIER)


func test_a_piece_straddling_a_relocated_wing_is_announced_as_returned() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/53
	var realm := await _wing_on_the_board()
	_place(
		realm, _bench(),
		Footprint.occupied(Footprint.Shape.STRAIGHT, 3, Vector2i(-6, 1), Vector2i(1, 0))
	)
	watch_signals(realm)
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	realm.carry.aim(Vector2i(-1, -6))
	assert_true(realm.carry.place())
	await wait_frames(1)
	assert_signal_emitted(realm, "piece_returned")
	assert_eq(realm.state.geometry.hexes().size(), 98 + PIER, "no hexes were lost")


func test_a_wing_whose_lift_would_orphan_the_board_is_not_lifted() -> void:
	var realm := await _wing_on_the_board()
	realm.state.geometry.attach(_disc(), 0, Vector2i(-10, 2))
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	assert_false(realm.carry.is_carrying())


func test_lifting_a_shrine_at_full_capacity_does_nothing() -> void:
	# Capacity limits how many shrines stand
	# (https://github.com/snackpackgames/cosmicparade/issues/325), so a lift past it must be
	# inert rather than standing one more.
	var realm := await _realm()
	for hex in [Vector2i(-2, 0), Vector2i(2, 0)]:
		_place(realm, _shrine_piece(), [hex] as Array[Vector2i])
	assert_eq(realm.state.shrine_room(), 0)

	realm.lift_from_inventory(Realm.STOCK_SHRINE)

	assert_false(realm.carry.is_carrying())
	assert_eq(realm.state.placements.size(), 4, "the Altar, the Mooring and the two shrines")


func test_a_shrine_lifted_from_the_storeroom_lands_as_a_shrine_placement() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(Realm.STOCK_SHRINE)
	realm.carry.aim(Vector2i(2, 0))
	realm.carry.place()
	assert_eq(realm.state.vessel_placements().size(), 1)
	assert_eq(realm.state.shrine_room(), 1)
	assert_eq(realm.storeroom.count(Realm.STOCK_SHRINE), 1)


func test_a_shrine_placed_from_the_storeroom_arrives_with_an_empty_vessel() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/75 -- a shrine projects what is
	# offered, and nothing has been offered yet.
	var realm := await _realm()
	realm.lift_from_inventory(Realm.STOCK_SHRINE)
	realm.carry.place()
	assert_eq(realm.state.shrine_zones().size(), 0)


func test_the_altar_can_be_lifted_and_cancelled_back() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i.ZERO)
	realm.lift_under_cursor()
	assert_true(realm.carry.is_carrying())
	assert_null(realm.state.occupant_at(Vector2i.ZERO))

	realm.carry.cancel()

	assert_not_null(realm.state.occupant_at(Vector2i.ZERO))
	assert_eq(realm.state.altar_hexes().size(), 3)


func test_there_is_no_way_to_stow_the_altar() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/77 — "must have one" is
	# enforced by the absence of a destination, not by a check.
	var realm := await _realm()
	assert_eq(realm.storeroom.count(Realm.STOCK_SHRINE), 2)
	realm.cursor.aim_at(Vector2i.ZERO)
	realm.lift_under_cursor()
	realm.carry.cancel()
	assert_eq(realm.storeroom.count(Realm.STOCK_SHRINE), 2)
	assert_false(realm.storeroom.holds(Realm.ALTAR))


func test_an_unfunded_realm_cannot_swell() -> void:
	var realm := await _realm()
	realm.balance.adherents = 0
	realm.take_ring()
	assert_eq(realm.state.geometry.hexes().size(), 37 + PIER)
	assert_eq(realm.swell.tiers_taken, 0)


func test_buying_a_wing_debits_once_the_player_has_sited_it() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/76 -- affordability gates
	# entering the carry, the commit performs the geometry, the debit follows the hexes.
	var realm := await _realm_at_the_wings()
	realm.begin_wing_swell(_disc())
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.balance.adherents, 1000, "nothing is taken while the wing is in hand")
	realm.carry.aim(Vector2i(-7, 1))
	assert_true(realm.carry.place())
	await wait_frames(1)
	assert_eq(realm.state.geometry.hexes().size(), 98 + PIER)
	assert_eq(realm.balance.adherents, 960)
	assert_eq(realm.swell.tiers_taken, 3)


func test_a_wing_swell_the_player_cannot_afford_never_begins() -> void:
	# The unmet price stops the carry beginning; it is not
	# https://github.com/snackpackgames/cosmicparade/issues/62's refusal.
	var realm := await _realm()
	realm.take_ring()
	realm.take_ring()
	assert_eq(realm.balance.adherents, 0)

	realm.begin_wing_swell(_disc())

	assert_false(realm.carry.is_carrying())
	assert_eq(realm.state.geometry.hexes().size(), 91 + PIER)
	assert_eq(realm.swell.tiers_taken, 2)


func test_a_wing_siting_the_geometry_refuses_debits_nothing() -> void:
	# Review Focus 2. An illegal siting inside the carry is
	# https://github.com/snackpackgames/cosmicparade/issues/62's refusal: the player keeps
	# carrying and the balance never moved.
	var realm := await _realm_at_the_wings()
	realm.begin_wing_swell(_disc())
	realm.carry.aim(Vector2i.ZERO)

	assert_false(realm.carry.place(), "a wing cannot land on the board it is growing")

	assert_true(realm.carry.is_carrying())
	assert_eq(realm.balance.adherents, 1000)
	assert_eq(realm.swell.tiers_taken, 2)


func test_cancelling_a_wing_carry_costs_nothing() -> void:
	# Review Focus 2. https://github.com/snackpackgames/cosmicparade/issues/76 -- the
	# debit waits for hexes to arrive, so a cancel leaves board and balance untouched.
	var realm := await _realm_at_the_wings()
	var hexes_before: int = realm.state.geometry.hexes().size()
	var adherents_before: int = realm.balance.adherents

	realm.begin_wing_swell(_disc())
	realm.carry.cancel()

	assert_eq(realm.state.geometry.hexes().size(), hexes_before)
	assert_eq(realm.balance.adherents, adherents_before)
	assert_eq(realm.swell.tiers_taken, 2)


func test_placing_furniture_never_debits() -> void:
	# The completion is wired only while a wing Swell is the thing in hand.
	var realm := await _realm_at_the_wings()
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(3, 0))
	assert_true(realm.carry.place())
	await wait_frames(1)
	assert_eq(realm.balance.adherents, 1000)
	assert_eq(realm.swell.tiers_taken, 2)


func test_a_cancelled_wing_swell_leaves_the_next_placement_unpriced() -> void:
	# The wiring is per carry, so an abandoned purchase cannot charge for what follows it.
	var realm := await _realm_at_the_wings()
	realm.begin_wing_swell(_disc())
	realm.carry.cancel()

	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(3, 0))
	assert_true(realm.carry.place())

	assert_eq(realm.balance.adherents, 1000)
	assert_eq(realm.swell.tiers_taken, 2)


func test_a_wing_the_altar_is_standing_across_is_not_lifted() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/77 -- the straddling path hands
	# furniture back to the player, and the Altar has no destination, so this is a second
	# named cause on the refusal a disconnecting lift already earns.
	var realm := await _wing_on_the_board()
	var altar: PieceDefinition = Realm.ALTAR
	realm.state.remove(realm.state.occupant_at(Vector2i.ZERO))
	_place(
		realm, altar, Footprint.occupied(Footprint.Shape.TRIANGLE, 3, Vector2i(-5, 0), Vector2i.ZERO)
	)
	assert_true(realm.state.altar_straddles_wing(0))

	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()

	assert_false(realm.carry.is_carrying())
	assert_eq(realm.state.geometry.hexes().size(), 98 + PIER, "the wing is still on the board")


func test_carrying_the_altar_clear_frees_the_wing_again() -> void:
	# Nothing is permanently pinned: the recourse is always available.
	var realm := await _wing_on_the_board()
	var altar: PieceDefinition = Realm.ALTAR
	realm.state.remove(realm.state.occupant_at(Vector2i.ZERO))
	_place(
		realm, altar, Footprint.occupied(Footprint.Shape.TRIANGLE, 3, Vector2i(-5, 0), Vector2i.ZERO)
	)
	realm.cursor.aim_at(Vector2i(-5, 0))
	realm.lift_under_cursor()
	realm.carry.aim(Vector2i(3, 0))
	assert_true(realm.carry.place())
	await wait_frames(1)

	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()

	assert_true(realm.carry.is_carrying())


func test_every_wing_figure_costs_the_same() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/85 put the choice behind
	# OS.is_debug_build(), and https://github.com/snackpackgames/cosmicparade/issues/53's
	# four figures are all 6 or 7 hexes, which is what makes the price readable beforehand.
	var realm := await _realm_at_the_wings()
	assert_eq(Realm.WING_SHAPES.size(), 4)
	for shape: WingShape in Realm.WING_SHAPES:
		assert_between(shape.offsets.size(), 6, 7, shape.shape_name)
		realm.begin_wing_swell(shape)
		assert_true(realm.carry.is_carrying(), shape.shape_name)
		assert_eq(realm.swell.cost_for_next(), 40)
		realm.carry.cancel()
	assert_eq(realm.balance.adherents, 1000)


func test_a_wing_carrying_the_whole_altar_is_still_lifted() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/53 relocates a wing with its
	# contents, so an Altar wholly aboard travels rather than pinning it.
	var realm := await _wing_on_the_board()
	var altar: PieceDefinition = Realm.ALTAR
	realm.state.remove(realm.state.occupant_at(Vector2i.ZERO))
	_place(
		realm, altar, Footprint.occupied(Footprint.Shape.TRIANGLE, 3, Vector2i(-7, 1), Vector2i.ZERO)
	)
	assert_false(realm.state.altar_straddles_wing(0))

	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()

	assert_true(realm.carry.is_carrying())



func test_emptying_a_vessel_drops_its_ground_and_leaves_the_shrine_standing() -> void:
	# Review Focus 5. https://github.com/snackpackgames/cosmicparade/issues/38 -- the ground
	# drops at once; https://github.com/snackpackgames/cosmicparade/issues/55 -- the piece
	# stays, because criteria are never re-checked.
	var realm := await _realm()
	_fed_shrine(realm, Vector2i(-2, 0))
	_fed_shrine(realm, Vector2i(-2, 1))
	_recommit(realm)
	assert_gt(_top(realm, Vector2i(-2, 0)), 0.0, "two Forest zones overlap there")

	realm.cursor.aim_at(Vector2i(-2, 0))
	realm.empty_vessel_under_cursor()

	assert_eq(_top(realm, Vector2i(-2, 0)), 0.0, "the ground it raised drops at once")
	assert_eq(realm.state.vessel_placements().size(), 2, "both shrines keep standing")
	assert_eq(realm.state.shrine_zones().size(), 1, "one vessel is empty")

	realm.cursor.aim_at(Vector2i(1, 0))
	realm.empty_vessel_under_cursor()

	assert_eq(realm.state.placements.size(), 4, "inert over the Altar, which is no shrine")
