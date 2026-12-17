extends GutTest
## The realm lifts from its Storeroom and puts pieces back in it.
## https://github.com/snackpackgames/cosmicparade/issues/332

const REALM_SCENE := preload("res://realm/realm.tscn")
const STOOL := preload("res://data/realm/furniture/mushroom_stool.tres")
const BENCH := preload("res://data/realm/furniture/fern_bench.tres")
const SHRINE := preload("res://data/realm/shrine/plain_shrine.tres")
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


func test_a_new_realm_holds_the_placeholder_set() -> void:
	var realm := await _realm()
	assert_eq(realm.storeroom.count(STOOL), 3)
	assert_eq(realm.storeroom.count(SHRINE), 2)


func test_lifting_takes_one_and_cancelling_puts_it_back() -> void:
	var realm := await _realm()
	assert_true(realm.lift_from_inventory(STOOL))
	assert_eq(realm.storeroom.count(STOOL), 2)
	realm.carry.cancel()
	assert_eq(realm.storeroom.count(STOOL), 3)


func test_placing_keeps_it_taken() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	realm.carry.aim(Vector2i(2, 0))
	assert_true(realm.carry.place())
	assert_eq(realm.storeroom.count(STOOL), 2)


func test_a_piece_at_zero_is_refused() -> void:
	var realm := await _realm()
	for i in 3:
		realm.storeroom.take(STOOL)
	assert_eq(realm.lift_refusal(STOOL), Realm.NONE_LEFT)
	assert_false(realm.lift_from_inventory(STOOL))
	assert_false(realm.carry.is_carrying())


func test_a_shrine_at_full_capacity_is_refused() -> void:
	var realm := await _realm()
	for hex in [Vector2i(-2, 0), Vector2i(2, 0)]:
		_place(realm, SHRINE, [hex] as Array[Vector2i])
	assert_eq(realm.lift_refusal(SHRINE), "Shrine capacity full (2/2)")
	assert_false(realm.lift_from_inventory(SHRINE))
	assert_eq(realm.storeroom.count(SHRINE), 2)


func test_standing_text_is_for_vessels_only() -> void:
	var realm := await _realm()
	assert_eq(realm.standing_text(STOOL), "")
	assert_eq(realm.standing_text(SHRINE), "0/2 standing")


func test_a_ring_swell_grants_the_shrines_its_capacity_adds() -> void:
	var realm := await _realm()
	realm.balance.grant(100)
	realm.take_ring()
	assert_eq(realm.state.shrine_capacity, 3)
	assert_eq(realm.storeroom.count(SHRINE), 3)


func test_refill_resets_the_storeroom() -> void:
	var realm := await _realm()
	realm.storeroom.take(STOOL)
	realm.storeroom.take(STOOL)
	realm.refill_stock()
	assert_eq(realm.storeroom.count(STOOL), 3)


func test_a_displaced_piece_returns_to_the_storeroom() -> void:
	# A shrine is a single hex and can never straddle a seam, so the offering give-back is
	# tested through stow instead.
	var realm := await _wing_on_the_board()
	_place(
		realm, BENCH,
		Footprint.occupied(Footprint.Shape.STRAIGHT, 3, Vector2i(-6, 1), Vector2i(1, 0))
	)
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	realm.carry.aim(Vector2i(-1, -6))
	assert_true(realm.carry.place())
	await wait_frames(1)
	assert_eq(realm.storeroom.count(BENCH), 4)
