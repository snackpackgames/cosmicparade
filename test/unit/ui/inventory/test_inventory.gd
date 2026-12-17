extends GutTest
## The Inventory node: a HUD button that counts the Storeroom and opens the menu, and a lift that
## closes the menu before it asks the realm.
## https://github.com/snackpackgames/cosmicparade/issues/334

const INVENTORY_SCENE := preload("res://ui/inventory/inventory.tscn")
const PLACEHOLDER := "res://data/realm/storeroom_set/placeholder.tres"
const BENCH := preload("res://data/realm/furniture/fern_bench.tres")

var _store: Storeroom


func _inventory() -> Inventory:
	_store = Storeroom.starting(load(PLACEHOLDER))
	var inventory: Inventory = add_child_autofree(INVENTORY_SCENE.instantiate())
	inventory.bind(
		_store,
		func(_definition: PieceDefinition) -> String: return "",
		func(_definition: PieceDefinition) -> String: return ""
	)
	await wait_process_frames(1)
	return inventory


func test_the_hud_button_counts_the_storeroom() -> void:
	var inventory := await _inventory()
	assert_eq(inventory.hud_button().text, "Inventory · 11")
	_store.take(BENCH)
	assert_eq(inventory.hud_button().text, "Inventory · 10")


func test_the_hud_button_opens_the_menu() -> void:
	var inventory := await _inventory()
	inventory.hud_button().pressed.emit()
	assert_true(inventory.is_menu_open())


func test_a_lift_closes_the_menu_then_asks() -> void:
	var inventory := await _inventory()
	inventory.open_menu()
	var open_when_asked: Array[bool] = []
	inventory.lift_requested.connect(
		func(_definition: PieceDefinition) -> void: open_when_asked.append(inventory.is_menu_open())
	)
	watch_signals(inventory)
	inventory.menu().select(BENCH)
	inventory.menu().lift_button().pressed.emit()
	assert_signal_emitted_with_parameters(inventory, "lift_requested", [BENCH])
	assert_eq(open_when_asked, [false] as Array[bool])
	assert_false(inventory.is_menu_open())


func test_toggle_closes_an_open_menu() -> void:
	var inventory := await _inventory()
	inventory.toggle_menu()
	assert_true(inventory.is_menu_open())
	inventory.toggle_menu()
	assert_false(inventory.is_menu_open())


func test_a_new_inventory_shows_the_tray() -> void:
	var inventory := await _inventory()
	assert_eq(inventory.pinned, Inventory.TRAY)
	assert_true(inventory.tray().visible)
	assert_false(inventory.drawer().visible)


func test_pinning_the_drawer_swaps_the_shell_and_closes_the_menu() -> void:
	var inventory := await _inventory()
	inventory.open_menu()
	inventory.menu().pin_drawer_button().pressed.emit()
	assert_eq(inventory.pinned, Inventory.DRAWER)
	assert_false(inventory.is_menu_open())
	assert_true(inventory.drawer().visible)
	assert_false(inventory.tray().visible)


func test_pinning_the_tray_from_the_menu() -> void:
	var inventory := await _inventory()
	inventory.pin(Inventory.DRAWER)
	inventory.open_menu()
	assert_eq(inventory.menu().pin_tray_button().text, "Pin as tray")
	assert_eq(inventory.menu().pin_drawer_button().text, "Pin as drawer")
	inventory.menu().pin_tray_button().pressed.emit()
	assert_eq(inventory.pinned, Inventory.TRAY)
	assert_true(inventory.tray().visible)


func test_minimize_unpins_and_leaves_the_button() -> void:
	var inventory := await _inventory()
	inventory.tray().minimize_button().pressed.emit()
	assert_eq(inventory.pinned, Inventory.NONE)
	assert_false(inventory.tray().visible)
	assert_false(inventory.drawer().visible)
	assert_true(inventory.hud_button().visible)


func test_the_shell_hides_while_the_menu_is_open_and_returns_on_close() -> void:
	var inventory := await _inventory()
	inventory.open_menu()
	assert_false(inventory.tray().visible)
	inventory.close_menu()
	assert_true(inventory.tray().visible)


func test_the_shell_returns_after_a_lift_from_the_menu() -> void:
	var inventory := await _inventory()
	inventory.open_menu()
	inventory.menu().select(BENCH)
	inventory.menu().lift_button().pressed.emit()
	assert_true(inventory.tray().visible)


func test_the_shells_full_menu_button_opens_the_menu() -> void:
	var inventory := await _inventory()
	inventory.tray().full_menu_button().pressed.emit()
	assert_true(inventory.is_menu_open())
	inventory.close_menu()
	inventory.pin(Inventory.DRAWER)
	inventory.drawer().full_menu_button().pressed.emit()
	assert_true(inventory.is_menu_open())


func test_a_slot_goes_out_as_a_lift() -> void:
	var inventory := await _inventory()
	watch_signals(inventory)
	inventory.tray().slot_for(BENCH).pressed.emit()
	assert_signal_emitted_with_parameters(inventory, "lift_requested", [BENCH])


func test_carrying_folds_only_the_drawer() -> void:
	var inventory := await _inventory()
	inventory.set_carrying(true, "Fern Bench")
	assert_true(inventory.drawer().is_rail())
	assert_true(inventory.tray().visible)


func _centre(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func test_the_target_follows_the_pinned_shell() -> void:
	var inventory := await _inventory()
	var stool: PieceDefinition = load("res://data/realm/furniture/mushroom_stool.tres")
	assert_eq(inventory.target_position(stool), _centre(inventory.tray().slot_for(stool)))
	inventory.pin(Inventory.DRAWER)
	assert_eq(inventory.target_position(stool), _centre(inventory.drawer().row_for(stool)))
	inventory.set_carrying(true, "Fern Bench")
	assert_eq(inventory.target_position(stool), _centre(inventory.drawer().chip_for(stool)))
	inventory.minimize()
	assert_eq(inventory.target_position(stool), _centre(inventory.hud_button()))


func test_a_piece_the_shell_has_no_slot_for_lands_on_the_hud_button() -> void:
	var inventory := await _inventory()
	var altar: PieceDefinition = load("res://data/realm/altar/altar.tres")
	assert_eq(inventory.target_position(altar), _centre(inventory.hud_button()))


func test_pulse_scales_the_target_up() -> void:
	var inventory := await _inventory()
	var slot := inventory.tray().slot_for(BENCH)
	inventory.pulse(BENCH)
	await wait_seconds(Inventory.PULSE_SECONDS / 4.0)
	assert_gt(slot.scale.x, 1.0)
	await wait_seconds(Inventory.PULSE_SECONDS)
	assert_almost_eq(slot.scale.x, 1.0, 0.001)
