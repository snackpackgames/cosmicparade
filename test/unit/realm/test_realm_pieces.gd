extends GutTest
## The realm scene's pieces: each one a node under `%Pieces` that draws itself, ghost and spill
## included, with the realm only telling it what ground it stands on. Its own file rather than
## more cases in `test_realm.gd`: the subject is the scene's piece nodes, not the carry the realm
## runs, and it keeps `test_realm.gd` under the public-method cap in `.gdlintrc`.

const REALM_SCENE := preload("res://realm/realm.tscn")


func _stool() -> Furniture:
	return load("res://data/realm/furniture/mushroom_stool.tres")


func _bench() -> Furniture:
	return load("res://data/realm/furniture/fern_bench.tres")


func _disc() -> WingShape:
	return load("res://data/realm/wing_shape/disc.tres")


# A piece standing on the realm's board, the way a commit leaves one: posed, indexed, and under
# `%Pieces` with the rest.
func _place(realm: Realm, definition: PieceDefinition, hexes: Array[Vector2i]) -> BoardPiece:
	var piece := BoardPiece.create(definition, realm.state)
	piece.set_pose(0, hexes)
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	return piece


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_process_frames(1)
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


## A radius-5 core with a disc wing anchored at (7, -1): 98 spaces, the wing's index 0.
func _wing_on_the_board() -> Realm:
	var realm := await _realm()
	realm.take_ring()
	realm.take_ring()
	realm.attach_wing(_disc())
	realm.carry.aim(Vector2i(-7, 1))
	realm.carry.place()
	await wait_process_frames(1)
	return realm


# The piece in hand, found by asking the carriable for its owner.
func _held_piece(realm: Realm) -> BoardPiece:
	return realm.carry.carriable.get_parent()


func _prisms(piece: BoardPiece) -> PrismStack:
	return piece.get_node("Prisms")


# Drawing and clearing queue-frees the prisms and posts a piece replaces; one frame lets them go
# before GUT counts orphans.
func after_each() -> void:
	await wait_process_frames(1)



func test_carrying_over_the_rim_draws_the_spill_without_refusing_the_placement() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/59
	var realm := await _realm()
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(-3, 1))
	assert_true(realm.carry.verdict().allowed)
	assert_eq(_held_piece(realm).projector().spilled_hexes().size(), 2, "the piece spills it")
	assert_eq(realm.board.refused_hexes(), [] as Array[Vector2i])


# Review Focus 2: a piece built for a lift that never landed is not left behind.
func test_cancelling_a_lift_from_inventory_leaves_no_piece_node() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(_stool())
	realm.carry.cancel()
	await get_tree().process_frame
	assert_eq(realm.get_node("%Pieces").get_child_count(), 2, "only the Altar and the Mooring")


func test_cancelling_a_wing_swell_leaves_no_wing_node() -> void:
	var realm := await _realm_at_the_wings()
	var before := realm.board.get_child_count()
	realm.begin_wing_swell(_disc())
	assert_eq(realm.board.get_child_count(), before + 1, "the wing in hand is a node")
	realm.carry.cancel()
	await get_tree().process_frame
	assert_eq(realm.board.get_child_count(), before, "and it went with the cancel")


func test_a_wing_bought_and_sited_is_drawn_by_the_node_that_was_carried() -> void:
	var realm := await _realm_at_the_wings()
	realm.begin_wing_swell(_disc())
	var carried: Node = realm.carry.carriable.get_parent()
	realm.carry.aim(Vector2i(-7, 1))
	assert_true(realm.carry.place())
	await wait_process_frames(1)
	assert_eq(realm.board.wing_node(realm.state.geometry.wings[0]), carried)


# Review Focus 3: what a wing shakes loose is handed back by name and stops being a piece.
func test_a_straddler_is_announced_with_its_definition_and_freed() -> void:
	var realm := await _wing_on_the_board()
	var straddler := _place(
		realm, _bench(),
		Footprint.occupied(Footprint.Shape.STRAIGHT, 3, Vector2i(-6, 1), Vector2i(1, 0))
	)
	watch_signals(realm)
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	realm.carry.aim(Vector2i(-1, -6))
	assert_true(realm.carry.place())
	await wait_process_frames(1)
	assert_signal_emitted_with_parameters(realm, "piece_returned", [_bench()])
	assert_false(is_instance_valid(straddler), "it is no longer a piece anywhere")


func test_every_placed_piece_draws_itself_under_pieces() -> void:
	var realm := await _realm()
	var stool := _place(realm, _stool(), [Vector2i(-2, 0)] as Array[Vector2i])
	realm._refresh_view()
	assert_eq(stool.get_parent(), realm.pieces)
	assert_eq(_prisms(stool).prism_count(), 1)
	assert_eq(_prisms(stool).collision_layer, 2, "solid, on the furniture layer")


func test_a_piece_placed_from_outside_is_adopted_under_pieces() -> void:
	var realm := await _realm()
	var stool := BoardPiece.create(_stool(), realm.state)
	stool.set_pose(0, [Vector2i(-2, 0)] as Array[Vector2i])
	realm.state.place(stool)
	realm._refresh_view()
	assert_eq(stool.get_parent(), realm.pieces)


func test_ending_a_carry_leaves_the_placed_pieces_drawn() -> void:
	var realm := await _realm()
	var stool := _place(realm, _stool(), [Vector2i(-2, 0)] as Array[Vector2i])
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(2, 0))
	realm.carry.cancel()
	await wait_process_frames(1)
	assert_eq(_prisms(stool).prism_count(), 1)


func test_the_piece_in_hand_is_the_ghost() -> void:
	var realm := await _bare_realm()
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(1, 0))
	var held := _held_piece(realm)
	assert_eq(held.get_parent(), realm.pieces)
	assert_eq(_prisms(held).collision_layer, 0, "the cursor's ray passes through it")
	assert_eq(_prisms(held).prism_count(), 1)


func test_a_piece_lifted_off_with_a_wing_draws_nothing_for_the_carry() -> void:
	var realm := await _wing_on_the_board()
	var stool := _place(realm, _stool(), [Vector2i(-7, 1)] as Array[Vector2i])
	realm._refresh_view()
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	await wait_process_frames(1)
	assert_eq(_prisms(stool).prism_count(), 0, "its ground is in hand")
	realm.carry.cancel()
	assert_eq(_prisms(stool).prism_count(), 1, "and it stands again when the wing comes back")


# The sticky orientation is only for things from inventory: a piece lifted off the board keeps
# its own. https://github.com/snackpackgames/cosmicparade/issues/56
func test_lifting_a_placed_piece_keeps_its_own_orientation_over_the_sticky_one() -> void:
	var realm := await _bare_realm()
	var first := _place(realm, _stool(), [Vector2i(-2, 0)] as Array[Vector2i])
	first.set_pose(2, first.hexes)
	realm.cursor.aim_at(Vector2i(2, 0))
	realm.lift_from_inventory(_stool())
	for _step in 4:
		realm.carry.rotate_once()
	assert_true(realm.carry.place())
	realm.cursor.aim_at(Vector2i(-2, 0))
	realm.lift_under_cursor()
	assert_eq(realm.carry.orientation, 2, "its own, not the last placed 4")


func test_lifting_a_wing_keeps_its_own_steps_over_the_sticky_orientation() -> void:
	var realm := await _wing_on_the_board()
	realm.cursor.aim_at(Vector2i(-2, 0))
	realm.lift_from_inventory(_stool())
	realm.carry.rotate_once()
	realm.carry.rotate_once()
	assert_true(realm.carry.place())
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.carry.orientation, realm.state.geometry.carried.steps, "the wing's own steps")
	assert_eq(realm.carry.orientation, 0, "not the last placed 2")



func test_debug_lift_stone_lifts_a_standing_stone() -> void:
	var realm := await _realm()
	var event := InputEventAction.new()
	event.action = "debug_lift_stone"
	event.pressed = true
	realm._debug_input(event)
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.carry.carriable.get_parent().definition.resource_path,
			"res://data/realm/furniture/standing_stone.tres")
