extends GutTest
## Stow: a carried piece goes into the Storeroom instead of onto the board or back to its square.
## https://github.com/snackpackgames/cosmicparade/issues/333

const REALM_SCENE := preload("res://realm/realm.tscn")
const STOOL := preload("res://data/realm/furniture/mushroom_stool.tres")
const SHRINE := preload("res://data/realm/shrine/plain_shrine.tres")
const MOSS_PLUM := preload("res://data/realm/fruit/moss_plum.tres")
const DISC := preload("res://data/realm/wing_shape/disc.tres")


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	realm.balance.grant(30)
	return realm


func _place(realm: Realm, definition: PieceDefinition, hexes: Array[Vector2i]) -> BoardPiece:
	var piece := BoardPiece.create(definition, realm.state)
	piece.set_pose(0, hexes)
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	return piece


func _wing_on_the_board() -> Realm:
	var realm := await _realm()
	realm.take_ring()
	realm.take_ring()
	realm.attach_wing(DISC)
	realm.carry.aim(Vector2i(-7, 1))
	realm.carry.place()
	await wait_frames(1)
	return realm


func after_each() -> void:
	await wait_frames(1)


func test_stowing_a_placed_piece_takes_it_off_the_board_into_the_storeroom() -> void:
	var realm := await _realm()
	var stool := _place(realm, STOOL, [Vector2i(2, 0)] as Array[Vector2i])
	realm.cursor.aim_at(Vector2i(2, 0))
	realm.lift_under_cursor()
	assert_true(realm.stow())
	assert_null(realm.state.occupant_at(Vector2i(2, 0)))
	assert_eq(realm.storeroom.count(STOOL), 4)
	await wait_process_frames(1)
	assert_false(is_instance_valid(stool))


func test_stowing_a_piece_from_the_storeroom_is_the_same_as_cancelling() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	assert_true(realm.stow())
	assert_false(realm.carry.is_carrying())
	assert_eq(realm.storeroom.count(STOOL), 3)


func test_stowing_a_fed_shrine_gives_its_offering_back() -> void:
	var realm := await _realm()
	var whole := realm.fruit_stock.whole(MOSS_PLUM)
	var shrine := _place(realm, SHRINE, [Vector2i(2, 0)] as Array[Vector2i])
	realm.offer(shrine, MOSS_PLUM)
	assert_eq(realm.fruit_stock.whole(MOSS_PLUM), whole - 1)
	realm.cursor.aim_at(Vector2i(2, 0))
	realm.lift_under_cursor()
	assert_true(realm.stow())
	assert_eq(realm.fruit_stock.whole(MOSS_PLUM), whole)
	assert_eq(realm.storeroom.count(SHRINE), 3)


func test_the_altar_cannot_be_stowed() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i.ZERO)
	realm.lift_under_cursor()
	assert_false(realm.stow())
	assert_true(realm.carry.is_carrying())
	realm.carry.cancel()


func test_a_wing_cannot_be_stowed() -> void:
	var realm := await _wing_on_the_board()
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	assert_false(realm.stow())
	assert_true(realm.carry.is_carrying())


func test_the_stow_key_stows() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	var event := InputEventAction.new()
	event.action = "realm_stow"
	event.pressed = true
	realm._unhandled_input(event)
	assert_false(realm.carry.is_carrying())
	assert_eq(realm.storeroom.count(STOOL), 3)
