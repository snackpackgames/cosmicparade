extends GutTest
## The Terrain node on the realm's board, reached through the realm scene.

const REALM_SCENE := preload("res://realm/realm.tscn")


func _stool() -> Furniture:
	return load("res://data/realm/furniture/mushroom_stool.tres")


func _stone() -> Furniture:
	return load("res://data/realm/furniture/standing_stone.tres")


func _disc() -> WingShape:
	return load("res://data/realm/wing_shape/disc.tres")


func _bare_realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_process_frames(1)
	realm.balance.grant(30)
	realm.state.remove(realm.state.occupant_at(Vector2i.ZERO))
	return realm


func _place(realm: Realm, definition: PieceDefinition, hexes: Array[Vector2i]) -> BoardPiece:
	var piece := BoardPiece.create(definition, realm.state)
	piece.set_pose(0, hexes)
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	return piece


func _commit(realm: Realm) -> void:
	realm.board.zones = realm.state.zones()
	realm.board.rebuild(realm.state.geometry.hexes())


func _key(a: Vector2i, b: Vector2i) -> Vector4i:
	var first := a if a.x < b.x or (a.x == b.x and a.y < b.y) else b
	var second := b if first == a else a
	return Vector4i(first.x, first.y, second.x, second.y)


func test_the_fall_fixture_grows_a_fall_and_biome_ground_on_the_board() -> void:
	var realm := await _bare_realm()
	_place(realm, _stool(), [Vector2i(0, 0)])
	_place(realm, _stool(), [Vector2i(1, 0)])
	_commit(realm)
	var terrain := realm.get_node("Terrain") as Terrain
	var body := terrain.feature_at(_key(Vector2i(1, -1), Vector2i(1, -2)))
	assert_not_null(body)
	assert_eq(body.get_parent(), realm.board.hex_space(Vector2i(1, -1)))
	assert_almost_eq(body.scale.y, Elevation.STEP_RATIO * HexCoordinates.CIRCUMRADIUS, 0.0001)


func test_a_lone_stool_covers_its_centre_only() -> void:
	var realm := await _bare_realm()
	_place(realm, _stool(), [Vector2i(-1, 0)])
	_commit(realm)
	assert_true(realm.board.hex_space(Vector2i(-1, 0)).has_cover())
	assert_false(realm.board.hex_space(Vector2i(0, 0)).has_cover())


func test_an_unchanged_feature_keeps_its_node_across_a_rebuild() -> void:
	var realm := await _bare_realm()
	_place(realm, _stool(), [Vector2i(0, 0)])
	_place(realm, _stool(), [Vector2i(1, 0)])
	_commit(realm)
	var terrain := realm.get_node("Terrain") as Terrain
	var key := _key(Vector2i(1, -1), Vector2i(1, -2))
	var before := terrain.feature_at(key)
	_commit(realm)
	assert_same(terrain.feature_at(key), before)


func test_removing_the_influence_vanishes_its_features() -> void:
	var realm := await _bare_realm()
	var first := _place(realm, _stool(), [Vector2i(0, 0)])
	_place(realm, _stool(), [Vector2i(1, 0)])
	_commit(realm)
	realm.state.remove(first)
	_commit(realm)
	var terrain := realm.get_node("Terrain") as Terrain
	assert_null(terrain.feature_at(_key(Vector2i(1, -1), Vector2i(1, -2))))


func test_aiming_a_stool_previews_its_cover_and_cancelling_reverts_it() -> void:
	var realm := await _bare_realm()
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(-1, 0))
	assert_true(realm.board.hex_space(Vector2i(-1, 0)).has_cover())
	realm.carry.cancel()
	assert_false(realm.board.hex_space(Vector2i(-1, 0)).has_cover())


func test_lifting_a_wing_drops_features_that_stood_on_it() -> void:
	var realm := await _bare_realm()
	realm.take_ring()
	realm.take_ring()
	realm.attach_wing(_disc())
	realm.carry.aim(Vector2i(7, -1))
	realm.carry.place()
	await wait_frames(1)
	_place(realm, _stone(), [Vector2i(8, -1)])
	_commit(realm)
	var terrain := realm.get_node("Terrain") as Terrain
	assert_gt(terrain.feature_count(), 0, "rim features stand on the wing")
	realm.cursor.aim_at(Vector2i(7, -1))
	realm.lift_wing_under_cursor()
	await wait_frames(1)
	_commit(realm)
	await wait_frames(2)
	var effects: InfluenceEffectTable = load(InfluenceEffectTable.BOARD_PATH)
	var features: TerrainFeatureTable = load(TerrainFeatureTable.BOARD_PATH)
	var sites := TerrainDerivation.sites(realm.board.hexes(), realm.board.zones, effects, features)
	assert_eq(terrain.feature_count(), sites.size())
