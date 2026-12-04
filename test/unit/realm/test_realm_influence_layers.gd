extends GutTest
## The three influence reading layers the realm toggles. Split from `test_realm.gd` to keep it
## under the public-method cap in `.gdlintrc`.
## https://github.com/snackpackgames/cosmicparade/issues/195

const REALM_SCENE := preload("res://realm/realm.tscn")
const STOOL := preload("res://data/realm/furniture/mushroom_stool.tres")


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm



func _action(action_name: String) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = true
	return event


func test_all_three_layers_start_on() -> void:
	var realm := await _realm()
	assert_eq(realm.influence_layers, BoardMaterial.LAYERS_ALL)
	assert_eq(realm.board.influence_layers(), BoardMaterial.LAYERS_ALL)


func test_each_toggle_flips_only_its_own_layer() -> void:
	var realm := await _realm()
	realm._unhandled_input(_action("realm_toggle_walls"))
	assert_eq(realm.influence_layers, BoardMaterial.LAYER_GLAZE | BoardMaterial.LAYER_SEAMS)
	assert_eq(realm.board.influence_layers(), realm.influence_layers)
	realm._unhandled_input(_action("realm_toggle_walls"))
	assert_eq(realm.influence_layers, BoardMaterial.LAYERS_ALL)


func test_toggling_a_layer_while_carrying_keeps_the_carry() -> void:
	var realm := await _realm()
	realm.state.remove(realm.state.occupant_at(Vector2i.ZERO))
	realm.lift_from_inventory(STOOL)
	realm._unhandled_input(_action("realm_toggle_seams"))
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.influence_layers, BoardMaterial.LAYER_GLAZE | BoardMaterial.LAYER_WALLS)
