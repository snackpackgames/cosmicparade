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
