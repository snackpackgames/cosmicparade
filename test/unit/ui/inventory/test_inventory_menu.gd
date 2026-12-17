extends GutTest
## The Inventory menu's Storeroom tab: a card per entry with its count, a detail pane and a Lift
## button that names the selected definition. Refused entries stay listed but dimmed.
## https://github.com/snackpackgames/cosmicparade/issues/334

const MENU_SCENE := preload("res://ui/inventory/inventory_menu.tscn")
const PLACEHOLDER := "res://data/realm/storeroom_set/placeholder.tres"

var _store: Storeroom


func before_each() -> void:
	_store = Storeroom.starting(load(PLACEHOLDER))


func _stool() -> PieceDefinition:
	return load("res://data/realm/furniture/mushroom_stool.tres")


func _bench() -> PieceDefinition:
	return load("res://data/realm/furniture/fern_bench.tres")


func _menu() -> InventoryMenu:
	var menu: InventoryMenu = add_child_autofree(MENU_SCENE.instantiate())
	var store := _store
	var refusal := func(definition: PieceDefinition) -> String:
		return "None left" if store.count(definition) == 0 else ""
	var standing := func(_definition: PieceDefinition) -> String: return ""
	menu.open(_store, refusal, standing)
	await wait_process_frames(1)
	return menu


func test_open_lists_every_entry_with_its_count() -> void:
	var menu := await _menu()
	assert_true(menu.is_open())
	assert_true(menu.card_for(_stool()).text.begins_with("Mushroom Stool ×3"))
	for definition in _store.entries():
		assert_not_null(menu.card_for(definition), definition.piece_name)


func test_only_the_storeroom_tab_is_enabled() -> void:
	var menu := await _menu()
	var tabs := menu.tab_buttons()
	assert_eq(tabs.size(), 3)
	assert_eq(tabs[0].text, "Storeroom")
	assert_false(tabs[0].disabled)
	assert_true(tabs[1].disabled)
	assert_true(tabs[2].disabled)


func test_detail_lists_the_criteria() -> void:
	var menu := await _menu()
	menu.select(_bench())
	var lines := menu.detail_lines()
	assert_eq(lines[0], "Fern Bench")
	for criterion in _bench().carriable.criteria:
		assert_has(lines, criterion.describe())


func test_lift_emits_the_selected_definition() -> void:
	var menu := await _menu()
	watch_signals(menu)
	menu.select(_bench())
	menu.lift_button().pressed.emit()
	assert_signal_emitted_with_parameters(menu, "lift_requested", [_bench()])


func test_an_entry_at_zero_stays_listed_and_dimmed() -> void:
	for i in 3:
		_store.take(_stool())
	var menu := await _menu()
	var card := menu.card_for(_stool())
	assert_not_null(card)
	assert_almost_eq(card.modulate.a, InventoryMenu.DIMMED, 0.001)
	assert_false(card.disabled, "a refused card can still be selected to read its detail")
	menu.select(_stool())
	assert_true(menu.lift_button().disabled)
	assert_eq(menu.lift_button().tooltip_text, "None left")
	assert_has(menu.detail_lines(), "None left")


func test_the_card_undims_when_the_count_returns() -> void:
	for i in 3:
		_store.take(_stool())
	var menu := await _menu()
	_store.add(_stool())
	var card := menu.card_for(_stool())
	assert_almost_eq(card.modulate.a, 1.0, 0.001)
	assert_true(card.text.begins_with("Mushroom Stool ×1"))


func test_the_first_entry_is_selected_on_open() -> void:
	var menu := await _menu()
	assert_eq(menu.detail_lines()[0], _store.entries()[0].piece_name)


func test_cancel_closes_and_is_handled() -> void:
	var menu := await _menu()
	watch_signals(menu)
	var event := InputEventAction.new()
	event.action = &"realm_cancel"
	event.pressed = true
	menu._input(event)
	assert_false(menu.is_open())
	assert_signal_emitted(menu, "closed")


func test_selecting_a_piece_the_storeroom_never_listed_shows_its_detail() -> void:
	var menu := await _menu()
	var altar: PieceDefinition = load("res://data/realm/altar/altar.tres")
	menu.select(altar)
	assert_eq(menu.detail_lines()[0], altar.piece_name)
