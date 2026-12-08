extends GutTest
## The realm opens a piece's action ring instead of lifting it, and ignores its own input while
## the ring is open.

const REALM_SCENE := preload("res://realm/realm.tscn")


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	realm.cursor.aim_at(Vector2i.ZERO)
	return realm


# Straight to the realm's handler: an injected event never reaches it in a headless run.
func _press(realm: Realm, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	realm._unhandled_input(event)


func _ring_button(realm: Realm, label: String) -> Button:
	for child in realm.action_ring.get_children():
		if child is Button and child.text == label:
			return child
	return null


func _stool() -> Furniture:
	return load("res://data/realm/furniture/mushroom_stool.tres")


func _place_stool(realm: Realm, hex: Vector2i) -> BoardPiece:
	var piece := BoardPiece.create(_stool(), realm.state)
	piece.set_pose(0, [hex] as Array[Vector2i])
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	return piece


func test_lift_or_place_over_the_altar_opens_the_ring_and_lifts_nothing() -> void:
	var realm := await _realm()
	_press(realm, &"realm_lift_or_place")
	assert_true(realm.is_ring_open())
	assert_false(realm.carry.is_carrying())


func test_summon_shows_disabled_with_its_reason() -> void:
	var realm := await _realm()
	assert_true(realm.open_ring_under_cursor())
	var summon := _ring_button(realm, "Summon")
	assert_true(summon.disabled)
	assert_eq(summon.tooltip_text, "No entities to summon yet")


func test_a_verb_without_a_handler_shows_not_available_yet() -> void:
	var realm := await _realm()
	realm.register_ring_action(&"lustre", "Lustre", Callable())
	realm.open_ring_under_cursor()
	assert_true(_ring_button(realm, "Lustre").disabled)
	assert_eq(_ring_button(realm, "Lustre").tooltip_text, "Not available yet")
	assert_false(_ring_button(realm, "Carry").disabled)


func test_choosing_carry_lifts_the_altar() -> void:
	var realm := await _realm()
	realm.open_ring_under_cursor()
	realm.action_ring.chosen.emit(&"carry")
	assert_true(realm.carry.is_carrying())


func test_a_registered_handler_is_handed_the_piece() -> void:
	var realm := await _realm()
	var seen: Array = []
	realm.register_ring_action(&"fire", "Fire", func(piece: BoardPiece) -> void: seen.append(piece))
	realm.open_ring_under_cursor()
	assert_false(_ring_button(realm, "Fire").disabled)
	realm.action_ring.chosen.emit(&"fire")
	assert_eq(seen.size(), 1)
	assert_eq(seen[0].definition.piece_name, "Altar")


func test_furniture_still_lifts_directly() -> void:
	var realm := await _realm()
	_place_stool(realm, Vector2i(2, 0))
	realm.cursor.aim_at(Vector2i(2, 0))
	_press(realm, &"realm_lift_or_place")
	assert_false(realm.is_ring_open())
	assert_true(realm.carry.is_carrying())


func test_the_ring_never_opens_while_carrying() -> void:
	var realm := await _realm()
	_place_stool(realm, Vector2i(2, 0))
	realm.cursor.aim_at(Vector2i(2, 0))
	realm.lift_under_cursor()
	realm.cursor.aim_at(Vector2i.ZERO)
	assert_false(realm.open_ring_under_cursor())
	_press(realm, &"realm_lift_or_place")
	assert_false(realm.is_ring_open())


func test_realm_input_is_ignored_while_the_ring_is_open() -> void:
	var realm := await _realm()
	realm.open_ring_under_cursor()
	var before := realm.cursor.targeted_hex
	_press(realm, &"realm_target_right")
	assert_eq(realm.cursor.targeted_hex, before)


func test_rotate_over_the_altar_does_nothing() -> void:
	var realm := await _realm()
	_press(realm, &"realm_rotate")
	assert_false(realm.carry.is_carrying())
	assert_false(realm.is_ring_open())
