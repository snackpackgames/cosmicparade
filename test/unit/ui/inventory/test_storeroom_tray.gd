extends GutTest
## The Storeroom tray: one slot per entry along the bottom, each with its footprint and a count
## badge, mouse-only, and refreshing as the Storeroom changes.
## https://github.com/snackpackgames/cosmicparade/issues/335

const PLACEHOLDER := "res://data/realm/storeroom_set/placeholder.tres"
const STOOL := preload("res://data/realm/furniture/mushroom_stool.tres")
const BENCH := preload("res://data/realm/furniture/fern_bench.tres")

var _store: Storeroom


func _tray() -> StoreroomTray:
	_store = Storeroom.starting(load(PLACEHOLDER))
	var store := _store
	var tray: StoreroomTray = add_child_autofree(StoreroomTray.new())
	tray.show_entries(
		_store,
		func(definition: PieceDefinition) -> String:
			return "None left" if store.count(definition) == 0 else "",
		func(_definition: PieceDefinition) -> String: return ""
	)
	await wait_process_frames(1)
	return tray


func test_one_slot_per_entry_with_its_count() -> void:
	var tray := await _tray()
	for definition in _store.entries():
		assert_not_null(tray.slot_for(definition), definition.piece_name)
	assert_eq(_store.entries().size(), 4)
	assert_eq(tray.badge_for(STOOL).text, "×3")


func test_a_slot_asks_for_its_piece() -> void:
	var tray := await _tray()
	watch_signals(tray)
	tray.slot_for(BENCH).pressed.emit()
	assert_signal_emitted_with_parameters(tray, "slot_pressed", [BENCH])


func test_the_hover_card_names_the_piece_and_its_criteria() -> void:
	var tray := await _tray()
	var tooltip := tray.slot_for(BENCH).tooltip_text
	assert_true(tooltip.begins_with("Fern Bench"))
	for criterion in BENCH.carriable.criteria:
		assert_string_contains(tooltip, criterion.describe())


func test_a_refused_slot_is_dimmed_and_disabled() -> void:
	var tray := await _tray()
	for i in 3:
		_store.take(STOOL)
	var slot := tray.slot_for(STOOL)
	assert_true(slot.disabled)
	assert_almost_eq(slot.modulate.a, InventoryMenu.DIMMED, 0.001)
	assert_string_contains(slot.tooltip_text, "None left")


func test_the_slot_follows_the_count() -> void:
	var tray := await _tray()
	for i in 3:
		_store.take(STOOL)
	assert_true(tray.slot_for(STOOL).disabled)
	_store.add(STOOL)
	assert_false(tray.slot_for(STOOL).disabled)
	assert_almost_eq(tray.slot_for(STOOL).modulate.a, 1.0, 0.001)
	assert_eq(tray.badge_for(STOOL).text, "×1")


func test_slots_take_no_focus() -> void:
	var tray := await _tray()
	assert_eq(tray.slot_for(STOOL).focus_mode, Control.FOCUS_NONE)
	assert_eq(tray.full_menu_button().focus_mode, Control.FOCUS_NONE)
	assert_eq(tray.minimize_button().focus_mode, Control.FOCUS_NONE)


func test_the_buttons_ask_for_the_full_menu_and_to_minimize() -> void:
	var tray := await _tray()
	watch_signals(tray)
	assert_eq(tray.full_menu_button().text, "Full menu")
	assert_eq(tray.minimize_button().text, "Minimize")
	tray.full_menu_button().pressed.emit()
	tray.minimize_button().pressed.emit()
	assert_signal_emitted(tray, "full_menu_requested")
	assert_signal_emitted(tray, "minimize_requested")
