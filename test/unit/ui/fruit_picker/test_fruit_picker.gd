extends GutTest
## The fruit picker: one row per fruit, reading what is in stock, disabled when there is none.
## https://github.com/snackpackgames/cosmicparade/issues/275

const PICKER_SCENE := preload("res://ui/fruit_picker/fruit_picker.tscn")


func _moss_plum() -> Fruit:
	return load("res://data/realm/fruit/moss_plum.tres")


func _ember_fig() -> Fruit:
	return load("res://data/realm/fruit/ember_fig.tres")


func _fruits() -> Array[Fruit]:
	return [_moss_plum(), _ember_fig()]


func _picker(stock: FruitStock) -> FruitPicker:
	var picker: FruitPicker = add_child_autofree(PICKER_SCENE.instantiate())
	picker.open(stock, _fruits())
	await wait_frames(1)
	return picker


func test_rows_read_name_and_whole_count() -> void:
	var picker := await _picker(FruitStock.starting(_fruits(), 4))
	assert_true(picker.is_open())
	assert_eq(picker.title(), "Offer to the shrine")
	assert_eq(picker.row_for(_moss_plum()).text, "Moss Plum ×4")
	assert_eq(picker.row_for(_ember_fig()).text, "Ember Fig ×4")
	assert_false(picker.row_for(_moss_plum()).disabled)


func test_spare_parades_show_on_the_row() -> void:
	var stock := FruitStock.starting(_fruits(), 4)
	stock.give_back(_moss_plum(), 2)
	var picker := await _picker(stock)
	assert_eq(picker.row_for(_moss_plum()).text, "Moss Plum ×4 · +2 parades")


func test_a_row_with_nothing_is_disabled() -> void:
	var stock := FruitStock.starting(_fruits(), 4)
	stock.refill([_ember_fig()] as Array[Fruit], 0)
	var picker := await _picker(stock)
	var row := picker.row_for(_ember_fig())
	assert_true(row.disabled)
	assert_eq(row.tooltip_text, "None in stock")


func test_a_row_with_only_spare_parades_can_be_offered() -> void:
	var stock := FruitStock.starting(_fruits(), 0)
	stock.give_back(_moss_plum(), 1)
	var picker := await _picker(stock)
	assert_false(picker.row_for(_moss_plum()).disabled)
	assert_eq(picker.row_for(_moss_plum()).text, "Moss Plum ×0 · +1 parades")


func test_focus_lands_on_the_first_enabled_row() -> void:
	var stock := FruitStock.starting(_fruits(), 4)
	stock.refill([_moss_plum()] as Array[Fruit], 0)
	var picker := await _picker(stock)
	assert_eq(picker.get_viewport().gui_get_focus_owner(), picker.row_for(_ember_fig()))


func test_pressing_a_row_chooses_it_and_closes() -> void:
	var picker := await _picker(FruitStock.starting(_fruits(), 4))
	watch_signals(picker)
	picker.row_for(_ember_fig()).pressed.emit()
	assert_signal_emitted_with_parameters(picker, "chosen", [_ember_fig()])
	assert_false(picker.is_open())


func test_ui_cancel_closes_it() -> void:
	var picker := await _picker(FruitStock.starting(_fruits(), 4))
	watch_signals(picker)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	picker._input(event)
	assert_false(picker.is_open())
	assert_signal_emitted(picker, "closed")
