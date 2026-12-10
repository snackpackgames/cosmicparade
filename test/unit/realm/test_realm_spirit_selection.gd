extends GutTest
## Selecting a spirit in the realm: the card it docks, gifts given from it, and the bond key.
## https://github.com/snackpackgames/cosmicparade/issues/277

const REALM_SCENE := preload("res://realm/realm.tscn")
const WEST := Vector2i(-2, 0)
const EAST := Vector2i(2, 0)
const SUN_DAISY := preload("res://data/spirits/gift/sun_daisy.tres")


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func _warden(realm: Realm) -> SpiritRecord:
	return realm.circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))


func _fed_shrine(realm: Realm, hex: Vector2i) -> BoardPiece:
	var piece := BoardPiece.create(realm.STOCK_SHRINE, realm.state)
	piece.set_pose(0, [hex] as Array[Vector2i])
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	piece.vessel().accept_offering(load("res://data/realm/fruit/moss_plum.tres"))
	return piece


# The warden arrives on its shrine and is held there, so roaming cannot walk it off mid-test.
func _warden_on_shrine(realm: Realm) -> Spirit:
	var shrine := _fed_shrine(realm, WEST)
	realm.pass_parade()
	var spirit := realm.spirit_layer.spirit_for(_warden(realm))
	spirit.set_process(false)
	assert_eq(spirit.hex(), shrine.hexes[0])
	return spirit


func _press(realm: Realm, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	realm._unhandled_input(event)


func test_lift_or_place_over_a_spirit_selects_it() -> void:
	var realm := await _realm()
	var spirit := await _warden_on_shrine(realm)
	realm.cursor.aim_at(WEST)
	_press(realm, &"realm_lift_or_place")
	assert_eq(realm.selected_spirit(), spirit)
	assert_true(realm.spirit_card.is_open())
	assert_has(realm.spirit_card.lines(), "Moss Warden")
	assert_true(realm.is_modal_open())


func test_a_spirit_on_a_piece_is_selected_first() -> void:
	var realm := await _realm()
	var spirit := await _warden_on_shrine(realm)
	realm.cursor.aim_at(WEST)
	_press(realm, &"realm_lift_or_place")
	assert_eq(realm.selected_spirit(), spirit)
	assert_false(realm.is_ring_open(), "the shrine's ring stays shut")
	assert_false(realm.carry.is_carrying())
	realm.deselect_spirit()
	spirit.position = HexCoordinates.center_of(EAST)
	_press(realm, &"realm_lift_or_place")
	assert_null(realm.selected_spirit())
	assert_true(realm.is_ring_open(), "once the spirit walks off, the ring opens as before")


func test_selecting_shows_the_ring_at_its_feet() -> void:
	var realm := await _realm()
	var spirit := await _warden_on_shrine(realm)
	var ring: MeshInstance3D = spirit.get_node("%SelectionRing")
	realm.select_spirit(spirit)
	assert_true(ring.visible)
	realm.deselect_spirit()
	assert_false(ring.visible)
	assert_false(realm.spirit_card.is_open())


func test_giving_from_the_card() -> void:
	var realm := await _realm()
	var spirit := await _warden_on_shrine(realm)
	realm.select_spirit(spirit)
	realm.spirit_card.give_button(SUN_DAISY).pressed.emit()
	assert_true(_warden(realm).gifted_this_parade)
	assert_has(realm.spirit_card.lines(), "♥ Sun Daisy")
	assert_has(realm.spirit_card.lines(), "Gifted this parade ✓")
	assert_true(realm.spirit_card.give_button(SUN_DAISY).disabled)


func test_a_selected_spirit_that_leaves_closes_its_card() -> void:
	var realm := await _realm()
	var spirit := await _warden_on_shrine(realm)
	realm.select_spirit(spirit)
	realm.state.vessel_placements()[0].vessel().empty()
	realm.pass_parade()
	assert_false(realm.spirit_card.is_open())
	assert_null(realm.selected_spirit())
	await wait_frames(1)
	assert_false(is_instance_valid(spirit))


func test_a_selected_spirit_that_stays_keeps_its_card() -> void:
	var realm := await _realm()
	var spirit := await _warden_on_shrine(realm)
	realm.select_spirit(spirit)
	realm.spirit_card.give_button(SUN_DAISY).pressed.emit()
	realm.pass_parade()
	assert_eq(realm.selected_spirit(), spirit)
	assert_true(realm.spirit_card.is_open())
	assert_does_not_have(realm.spirit_card.lines(), "Gifted this parade ✓", "a new parade")


func test_cancel_closes_the_card() -> void:
	var realm := await _realm()
	var spirit := await _warden_on_shrine(realm)
	realm.select_spirit(spirit)
	var event := InputEventAction.new()
	event.action = &"realm_cancel"
	event.pressed = true
	realm.spirit_card._input(event)
	assert_false(realm.spirit_card.is_open())
	assert_null(realm.selected_spirit())
	assert_false(realm.is_modal_open())


func test_an_outline_shows_its_hint() -> void:
	var realm := await _realm()
	var owl := realm.circle.record_for(load("res://data/spirits/spirit/cairn_owl.tres"))
	_fed_shrine(realm, WEST)
	realm.pass_parade()
	realm.select_spirit(realm.spirit_layer.spirit_for(owl))
	var hint := realm.outline_hint(owl)
	assert_eq(
		hint,
		"Something waits past the north-west shrine. "
		+ "Its fruit is right; the ground around the shrine isn't, yet."
	)
	assert_eq(realm.spirit_card.lines(), PackedStringArray(["An outline at the realm's edge", hint]))


func test_debug_bond_raises_the_selected_spirit_one_tier() -> void:
	var realm := await _realm()
	var spirit := await _warden_on_shrine(realm)
	var record := _warden(realm)
	realm.select_spirit(spirit)
	_press(realm, &"debug_raise_bond")
	assert_eq(realm.circle.tier_of(record), 2)
	assert_has(realm.spirit_card.lines(), "Bond  II")
	_press(realm, &"debug_raise_bond")
	assert_eq(realm.circle.tier_of(record), 3)
	var top := record.bond
	_press(realm, &"debug_raise_bond")
	assert_eq(record.bond, top, "nothing above the top tier")
