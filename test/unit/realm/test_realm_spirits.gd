extends GutTest
## Spirits standing in the realm after a parade.
## https://github.com/snackpackgames/cosmicparade/issues/276

const REALM_SCENE := preload("res://realm/realm.tscn")
const WEST := Vector2i(-2, 0)


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func _moss_plum() -> Fruit:
	return load("res://data/realm/fruit/moss_plum.tres")


func _warden(realm: Realm) -> SpiritRecord:
	return realm.circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))


func _fed_shrine(realm: Realm, hex: Vector2i, fruit: Fruit = null) -> BoardPiece:
	var piece := BoardPiece.create(realm.STOCK_SHRINE, realm.state)
	piece.set_pose(0, [hex] as Array[Vector2i])
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	piece.vessel().accept_offering(fruit if fruit != null else _moss_plum())
	return piece


func test_a_tick_brings_the_warden_onto_its_shrine() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	realm.pass_parade()
	var spirit := realm.spirit_layer.spirit_for(_warden(realm))
	assert_not_null(spirit)
	assert_false(spirit.outline)
	assert_eq(spirit.hex(), WEST)
	assert_eq(realm.spirit_layer.spirit_on_hex(WEST), spirit)


func test_an_outline_waits_beyond_the_board() -> void:
	var realm := await _realm()
	var owl := realm.circle.record_for(load("res://data/spirits/spirit/cairn_owl.tres"))
	_fed_shrine(realm, WEST)
	realm.pass_parade()
	assert_not_null(owl.outline_shrine)
	var spirit := realm.spirit_layer.spirit_for(owl)
	assert_not_null(spirit)
	assert_true(spirit.outline)
	assert_false(realm.state.geometry.has_hex(spirit.hex()))
	assert_eq(spirit.position.y, 0.0)


func test_a_departed_spirit_is_freed() -> void:
	var realm := await _realm()
	var shrine := _fed_shrine(realm, WEST)
	realm.pass_parade()
	var spirit := realm.spirit_layer.spirit_for(_warden(realm))
	shrine.vessel().empty()
	realm.pass_parade()
	assert_null(realm.spirit_layer.spirit_for(_warden(realm)))
	await wait_frames(1)
	assert_false(is_instance_valid(spirit), "its node is freed")


func test_a_kept_spirit_keeps_its_node() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	realm.pass_parade()
	var spirit := realm.spirit_layer.spirit_for(_warden(realm))
	realm.pass_parade()
	assert_eq(realm.spirit_layer.spirit_for(_warden(realm)), spirit)


func test_a_spirit_is_on_the_spirit_layer() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	realm.pass_parade()
	var spirit := realm.spirit_layer.spirit_for(_warden(realm))
	var body: StaticBody3D = spirit.get_node("%PickBody")
	assert_eq(body.collision_layer, 1 << 16)
	assert_eq(ProjectSettings.get_setting("layer_names/3d_physics/layer_17"), "spirit")
