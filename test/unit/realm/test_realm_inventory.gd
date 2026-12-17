extends GutTest
## The realm and its Inventory: `I` / gamepad Y opens the menu, even mid-carry; the open menu is
## modal; picking lifts, and picking mid-carry is cancel then lift.
## https://github.com/snackpackgames/cosmicparade/issues/334

const REALM_SCENE := preload("res://realm/realm.tscn")
const STOOL := preload("res://data/realm/furniture/mushroom_stool.tres")
const BENCH := preload("res://data/realm/furniture/fern_bench.tres")


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func _place(realm: Realm, definition: PieceDefinition, hexes: Array[Vector2i]) -> BoardPiece:
	var piece := BoardPiece.create(definition, realm.state)
	piece.set_pose(0, hexes)
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	return piece


func _press(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func after_each() -> void:
	Input.action_release(&"realm_cancel")
	await wait_frames(1)


func test_the_inventory_key_opens_the_menu_mid_carry() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	realm._unhandled_input(_press(&"realm_inventory"))
	assert_true(realm.inventory.is_menu_open())
	assert_true(realm.carry.is_carrying())
	assert_true(realm.is_modal_open())


func test_cancel_in_the_menu_keeps_the_carry() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	realm.inventory.open_menu()
	Input.parse_input_event(_press(&"realm_cancel"))
	await wait_process_frames(2)
	assert_false(realm.inventory.is_menu_open())
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.storeroom.count(STOOL), 2)


func test_place_is_ignored_while_the_menu_is_open() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	realm.inventory.open_menu()
	realm._unhandled_input(_press(&"realm_lift_or_place"))
	assert_true(realm.carry.is_carrying())


func test_picking_lifts_from_the_storeroom() -> void:
	var realm := await _realm()
	assert_true(realm.pick_from_inventory(BENCH))
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.storeroom.count(BENCH), 2)


func test_picking_while_carrying_swaps() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	assert_true(realm.pick_from_inventory(BENCH))
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.storeroom.count(STOOL), 3)
	assert_eq(realm.storeroom.count(BENCH), 2)


func test_a_refused_swap_leaves_the_hand_empty() -> void:
	var realm := await _realm()
	_place(realm, Realm.STOCK_SHRINE, [Vector2i(2, 0)] as Array[Vector2i])
	_place(realm, Realm.STOCK_SHRINE, [Vector2i(-2, 0)] as Array[Vector2i])
	realm.cursor.aim_at(Vector2i(2, 0))
	realm.lift_under_cursor()
	assert_true(realm.carry.is_carrying())
	assert_false(realm.pick_from_inventory(Realm.STOCK_SHRINE))
	assert_false(realm.carry.is_carrying())
	assert_eq(realm.state.shrines_standing(), 2)
	assert_eq(realm.storeroom.count(Realm.STOCK_SHRINE), 2)


func test_a_lift_from_the_menu_starts_a_carry() -> void:
	var realm := await _realm()
	realm.inventory.open_menu()
	realm.inventory.menu().select(BENCH)
	realm.inventory.menu().lift_button().pressed.emit()
	assert_false(realm.inventory.is_menu_open())
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.storeroom.count(BENCH), 2)


func test_the_drawer_folds_while_the_realm_carries() -> void:
	var realm := await _realm()
	realm.inventory.pin(Inventory.DRAWER)
	realm.lift_from_inventory(STOOL)
	assert_true(realm.inventory.drawer().is_rail())
	assert_string_contains(realm.inventory.drawer().rail_text(), "Carrying Mushroom Stool")
	realm.carry.cancel()
	assert_false(realm.inventory.drawer().is_rail())


func test_the_tray_stays_open_while_carrying() -> void:
	var realm := await _realm()
	assert_true(realm.inventory.tray().is_visible_in_tree())
	realm.lift_from_inventory(STOOL)
	assert_true(realm.inventory.tray().is_visible_in_tree())


func test_a_slot_click_does_not_reach_the_realm() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	await wait_process_frames(2)
	var slot := realm.inventory.tray().slot_for(BENCH)
	# The click arrives in window pixels; the stretch maps them onto the canvas the slot is laid out
	# on, so aim with the canvas-to-window transform.
	var at := realm.get_viewport().get_final_transform() * slot.get_global_rect().get_center()
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		Input.parse_input_event(click)
	await wait_process_frames(2)
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.storeroom.count(BENCH), 2, "the click picked the bench")
	assert_eq(realm.storeroom.count(STOOL), 3, "the stool went home rather than being placed")


func _flights(realm: Realm) -> int:
	var count := 0
	for child in realm.flight_layer.get_children():
		if child is PieceFlight:
			count += 1
	return count


func test_stowing_launches_a_flight_and_counts_at_once() -> void:
	var realm := await _realm()
	_place(realm, STOOL, [Vector2i(2, 0)] as Array[Vector2i])
	realm.cursor.aim_at(Vector2i(2, 0))
	realm.lift_under_cursor()
	realm.stow()
	assert_eq(realm.storeroom.count(STOOL), 4)
	assert_eq(_flights(realm), 1)


func test_cancelling_a_lift_from_the_storeroom_flies_home() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(STOOL)
	realm.carry.cancel()
	assert_eq(realm.storeroom.count(STOOL), 3)
	assert_eq(_flights(realm), 1)


func test_cancelling_a_board_lift_flies_nowhere() -> void:
	var realm := await _realm()
	_place(realm, STOOL, [Vector2i(2, 0)] as Array[Vector2i])
	realm.cursor.aim_at(Vector2i(2, 0))
	realm.lift_under_cursor()
	realm.carry.cancel()
	assert_eq(_flights(realm), 0)


func test_a_displaced_piece_flies_home() -> void:
	var realm := await _realm()
	realm.balance.grant(30)
	realm.take_ring()
	realm.take_ring()
	realm.attach_wing(preload("res://data/realm/wing_shape/disc.tres"))
	realm.carry.aim(Vector2i(-7, 1))
	realm.carry.place()
	await wait_frames(1)
	_place(realm, BENCH, Footprint.occupied(Footprint.Shape.STRAIGHT, 3, Vector2i(-6, 1),
			Vector2i(1, 0)))
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	realm.carry.aim(Vector2i(-1, -6))
	assert_true(realm.carry.place())
	assert_eq(realm.storeroom.count(BENCH), 4)
	assert_eq(_flights(realm), 1)
