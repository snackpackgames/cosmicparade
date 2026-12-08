extends GutTest
## The open bag: shelves that add, a contents panel that removes, renames and deletes, a rail that
## switches bags, and the controller actions that do the same.

const SCREEN_SCENE := preload("res://ui/cabinet/cabinet_screen.tscn")

var _roster: TileRoster
var _cabinet: Cabinet
var _screen: CabinetScreen


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_cabinet = Cabinet.new(load(BagRules.DEFAULT_PATH))
	_screen = SCREEN_SCENE.instantiate()
	add_child_autofree(_screen)


func after_each() -> void:
	await wait_process_frames(1)


func _named(items: Array, property: String, wanted: String) -> Resource:
	for item: Resource in items:
		if item.get(property) == wanted:
			return item
	return null


func _tile(
	clay_name := "Moss loam", glaze_name := "Copper", atmosphere := Atmosphere.Kind.OXIDATION
) -> Tile:
	return Tile.create(
		_named(_roster.clays, "clay_name", clay_name),
		_named(_roster.glazes, "glaze_name", glaze_name),
		atmosphere
	)


func _open_new_bag() -> Bag:
	_screen.open(_cabinet, _roster)
	_screen.bag_boxes().new_bag_button().pressed.emit()
	return _screen.opened_bag()


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_screen._input(event)


func test_clicking_a_shelf_stack_adds_a_copy() -> void:
	var tile := _tile()
	_cabinet.add(tile, 2)
	var bag := _open_new_bag()
	(_screen.shelves().stack_control(tile) as Button).pressed.emit()
	assert_eq(bag.listed_of(tile), 1)
	var texts: Array[String] = []
	for label in _screen.shelves().stack_control(tile).find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	assert_eq(texts, [" 1/2"] as Array[String])


func test_a_refused_stack_is_disabled_with_its_reason() -> void:
	var tile := _tile()
	_cabinet.add(tile, 5)
	var bag := _open_new_bag()
	for i in 3:
		(_screen.shelves().stack_control(tile) as Button).pressed.emit()
	assert_eq(bag.listed_of(tile), 3)
	var stack: Button = _screen.shelves().stack_control(tile)
	assert_true(stack.disabled)
	assert_eq(stack.tooltip_text, "Copy cap reached")


func test_minus_removes_a_copy() -> void:
	var tile := _tile()
	_cabinet.add(tile, 2)
	var bag := _open_new_bag()
	_cabinet.add_to_bag(bag, tile)
	_cabinet.add_to_bag(bag, tile)
	_screen.bag_contents().remove_button(tile).pressed.emit()
	assert_eq(bag.listed_of(tile), 1)


func test_renaming_on_submit() -> void:
	var bag := _open_new_bag()
	_screen.bag_contents().name_field().text_submitted.emit("Embers")
	assert_eq(bag.bag_name, "Embers")


func test_a_short_bag_lists_what_is_missing() -> void:
	var tile := _tile("Cinder clay", "Cobalt", Atmosphere.Kind.REDUCTION)
	_cabinet.add(tile, 2)
	var bag := _open_new_bag()
	_cabinet.add_to_bag(bag, tile)
	_cabinet.add_to_bag(bag, tile)
	_cabinet.take(tile)
	assert_has(_screen.bag_contents().lines(), "Missing 1 × Cinder clay · Cobalt Indigo")
	assert_has(_screen.bag_contents().lines(), "Needs 11 more to travel.")


func test_delete_asks_first() -> void:
	var bag := _open_new_bag()
	var contents := _screen.bag_contents()
	contents.delete_button().pressed.emit()
	assert_true(contents.confirm_dialog().visible)
	assert_eq(
		contents.confirm_dialog().dialog_text, "Delete \"Bag 1\"? The cabinet keeps its tiles."
	)
	assert_has(_cabinet.bags, bag)
	contents.confirm_dialog().confirmed.emit()
	assert_does_not_have(_cabinet.bags, bag)


func test_deleting_the_open_bag_returns_to_the_boxes() -> void:
	_open_new_bag()
	_screen.bag_contents().confirm_dialog().confirmed.emit()
	assert_eq(_screen.page, &"bags")
	assert_null(_screen.opened_bag())
	assert_eq(_screen.bag_boxes().box_count(), 1)


func test_bag_next_switches_the_open_bag() -> void:
	var first := _cabinet.new_bag()
	var second := _cabinet.new_bag()
	_screen.open(_cabinet, _roster)
	_screen.open_bag(first)
	_press(&"bag_next")
	assert_eq(_screen.opened_bag(), second)
	_press(&"bag_next")
	assert_eq(_screen.opened_bag(), first, "it wraps")
	_press(&"bag_prev")
	assert_eq(_screen.opened_bag(), second)


func test_bag_travel_toggles_the_mark() -> void:
	var bag := _open_new_bag()
	for clay in _roster.clays:
		for glaze in _roster.glazes:
			var tile := Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION)
			_cabinet.add(tile, 2)
			_cabinet.add_to_bag(bag, tile)
			_cabinet.add_to_bag(bag, tile)
	_press(&"bag_travel")
	assert_true(bag.travelling)
	assert_true(_screen.bag_rail().travel_check(bag).button_pressed)
	_press(&"bag_travel")
	assert_false(bag.travelling)


func test_bag_remove_takes_a_copy_of_the_focused_stack() -> void:
	var tile := _tile()
	_cabinet.add(tile, 2)
	var bag := _open_new_bag()
	_cabinet.add_to_bag(bag, tile)
	_cabinet.add_to_bag(bag, tile)
	_screen.shelves().stack_control(tile).grab_focus()
	_press(&"bag_remove")
	assert_eq(bag.listed_of(tile), 1)


func test_the_rail_goes_back_to_the_boxes() -> void:
	_open_new_bag()
	_screen.bag_rail().back_requested.emit()
	assert_eq(_screen.page, &"bags")
