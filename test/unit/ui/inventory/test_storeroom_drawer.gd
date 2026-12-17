extends GutTest
## The Storeroom drawer: a list down the right edge, one row per entry, each expanding in place to
## show its criteria. During a carry it folds to a rail naming the piece and how to end the carry.
## https://github.com/snackpackgames/cosmicparade/issues/335

const PLACEHOLDER := "res://data/realm/storeroom_set/placeholder.tres"
const STOOL := preload("res://data/realm/furniture/mushroom_stool.tres")
const BENCH := preload("res://data/realm/furniture/fern_bench.tres")
const SHRINE := preload("res://data/realm/shrine/plain_shrine.tres")

var _store: Storeroom


func _drawer() -> StoreroomDrawer:
	_store = Storeroom.starting(load(PLACEHOLDER))
	var store := _store
	var drawer: StoreroomDrawer = add_child_autofree(StoreroomDrawer.new())
	drawer.show_entries(
		_store,
		func(definition: PieceDefinition) -> String:
			return "None left" if store.count(definition) == 0 else "",
		func(definition: PieceDefinition) -> String:
			return "0/2 standing" if definition == SHRINE else ""
	)
	await wait_process_frames(1)
	return drawer


func test_one_row_per_entry() -> void:
	var drawer := await _drawer()
	for definition in _store.entries():
		assert_not_null(drawer.row_for(definition), definition.piece_name)
	assert_eq(drawer.row_for(BENCH).text, "Fern Bench ×3")
	assert_eq(drawer.row_for(BENCH).focus_mode, Control.FOCUS_NONE)


func test_a_row_asks_for_its_piece() -> void:
	var drawer := await _drawer()
	watch_signals(drawer)
	drawer.row_for(BENCH).pressed.emit()
	assert_signal_emitted_with_parameters(drawer, "slot_pressed", [BENCH])


func test_expanding_a_row_shows_its_criteria() -> void:
	var drawer := await _drawer()
	drawer.expand(BENCH)
	var lines := drawer.expanded_lines(BENCH)
	for criterion in BENCH.carriable.criteria:
		assert_has(lines, criterion.describe())
	assert_true(drawer.is_expanded(BENCH))


func test_an_expanded_shrine_shows_what_stands() -> void:
	var drawer := await _drawer()
	drawer.expand(SHRINE)
	assert_has(drawer.expanded_lines(SHRINE), "0/2 standing")


func test_carrying_folds_to_a_rail_naming_the_piece() -> void:
	var drawer := await _drawer()
	drawer.set_carrying(true, "Fern Bench")
	assert_true(drawer.is_rail())
	assert_string_contains(drawer.rail_text(), "Carrying Fern Bench")
	assert_string_contains(drawer.rail_text(), StoreroomDrawer.RAIL_HINT)
	assert_string_contains(drawer.rail_text(), "Mushroom Stool ×3")
	assert_false(drawer.row_for(BENCH).is_visible_in_tree())


func test_a_carry_with_no_piece_name_shows_no_name_line() -> void:
	var drawer := await _drawer()
	drawer.set_carrying(true, "")
	assert_true(drawer.is_rail())
	assert_false(drawer.rail_text().contains("Carrying"))
	assert_string_contains(drawer.rail_text(), StoreroomDrawer.RAIL_HINT)


func test_ending_the_carry_unfolds() -> void:
	var drawer := await _drawer()
	drawer.set_carrying(true, "Fern Bench")
	drawer.set_carrying(false, "")
	assert_false(drawer.is_rail())
	assert_true(drawer.row_for(BENCH).is_visible_in_tree())


func test_the_rail_follows_the_count() -> void:
	var drawer := await _drawer()
	drawer.set_carrying(true, "Mushroom Stool")
	_store.take(STOOL)
	assert_string_contains(drawer.rail_text(), "Mushroom Stool ×2")


func test_refused_rows_are_dimmed_and_disabled() -> void:
	var drawer := await _drawer()
	for i in 3:
		_store.take(STOOL)
	var row := drawer.row_for(STOOL)
	assert_true(row.disabled)
	assert_almost_eq(row.modulate.a, InventoryMenu.DIMMED, 0.001)
	drawer.expand(STOOL)
	assert_has(drawer.expanded_lines(STOOL), "None left")


func test_the_buttons_take_no_focus() -> void:
	var drawer := await _drawer()
	assert_eq(drawer.full_menu_button().text, "Full menu")
	assert_eq(drawer.minimize_button().text, "Minimize")
	assert_eq(drawer.full_menu_button().focus_mode, Control.FOCUS_NONE)
	assert_eq(drawer.minimize_button().focus_mode, Control.FOCUS_NONE)
