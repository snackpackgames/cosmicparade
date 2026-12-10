extends GutTest
## What a roaming spirit knows of the realm.
## https://github.com/snackpackgames/cosmicparade/issues/276

const REALM_SCENE := preload("res://realm/realm.tscn")


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func test_all_hexes_is_the_board() -> void:
	var realm := await _realm()
	assert_eq(realm.spirit_ground.all_hexes().size(), realm.board.hexes().size())


func test_hexes_of_a_domain_are_the_hexes_its_zones_cover() -> void:
	var realm := await _realm()
	assert_eq(realm.spirit_ground.hexes_of(Domain.Kind.FOREST).size(), 0, "no influence yet")
	var shrine := BoardPiece.create(realm.STOCK_SHRINE, realm.state)
	shrine.set_pose(0, [Vector2i(-2, 0)] as Array[Vector2i])
	realm.state.place(shrine)
	realm.pieces.add_child(shrine)
	shrine.vessel().accept_offering(load("res://data/realm/fruit/moss_plum.tres"))
	var forest := realm.spirit_ground.hexes_of(Domain.Kind.FOREST)
	assert_true(forest.has(Vector2i(-2, 0)))


func test_height_is_zero_off_the_board() -> void:
	var realm := await _realm()
	assert_eq(realm.spirit_ground.height_at(Vector2i(40, 40)), 0.0)


func test_beyond_edge_is_the_first_hex_off_the_board() -> void:
	var realm := await _realm()
	assert_eq(realm.spirit_ground.beyond_edge(Vector2i(-2, 0)), Vector2i(-4, 0))
	assert_false(realm.state.geometry.has_hex(Vector2i(-4, 0)))
	assert_true(realm.state.geometry.has_hex(Vector2i(-3, 0)))


func test_compass() -> void:
	var realm := await _realm()
	assert_eq(realm.spirit_ground.compass(Vector2i(-2, 0)), "north-west")
	assert_eq(realm.spirit_ground.compass(Vector2i(2, 0)), "south-east")
