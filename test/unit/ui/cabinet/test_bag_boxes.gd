extends GutTest
## The Bags tab: a box per bag with its status and travel toggle, and a box for a new bag.

const SCREEN_SCENE := preload("res://ui/cabinet/cabinet_screen.tscn")
const REALM_SCENE := preload("res://realm/realm.tscn")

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


func _tile(clay_index: int, glaze_index: int) -> Tile:
	return Tile.create(
		_roster.clays[clay_index], _roster.glazes[glaze_index], Atmosphere.Kind.OXIDATION
	)


# A bag listing `size` owned tiles, three copies of each base, so the copy cap never bites.
func _bag_of(size: int) -> Bag:
	var bag := _cabinet.new_bag()
	var listed := 0
	for clay_index in _roster.clays.size():
		for glaze_index in _roster.glazes.size():
			var tile := _tile(clay_index, glaze_index)
			for copy in 3:
				if listed >= size:
					return bag
				_cabinet.add(tile)
				_cabinet.add_to_bag(bag, tile)
				listed += 1
	return bag


func test_one_box_per_bag_plus_new() -> void:
	_cabinet.new_bag()
	_cabinet.new_bag()
	_screen.open(_cabinet, _roster)
	assert_eq(_screen.page, &"bags")
	assert_eq(_screen.bag_boxes().box_count(), 3)


func test_new_bag_makes_one_and_opens_it() -> void:
	_screen.open(_cabinet, _roster)
	_screen.bag_boxes().new_bag_button().pressed.emit()
	assert_eq(_cabinet.bags.size(), 1)
	assert_eq(_screen.page, &"bag")
	assert_eq(_screen.opened_bag(), _cabinet.bags[0])


func test_an_invalid_bag_cannot_be_marked_and_says_why() -> void:
	var bag := _bag_of(5)
	_screen.open(_cabinet, _roster)
	var travel := _screen.bag_boxes().travel_button(bag)
	assert_eq(travel.text, "Mark to travel")
	assert_true(travel.disabled)
	assert_eq(travel.tooltip_text, "Needs 7 more tiles to travel")


func test_a_ready_bag_marks_and_shows_travelling() -> void:
	var bag := _bag_of(12)
	_screen.open(_cabinet, _roster)
	_screen.bag_boxes().travel_button(bag).pressed.emit()
	assert_true(bag.travelling)
	assert_eq(_screen.bag_boxes().travel_button(bag).text, "✈ Travelling")


func test_an_invalid_travelling_bag_can_still_be_unmarked() -> void:
	var bag := _bag_of(12)
	_cabinet.mark_travel(bag)
	_cabinet.take(bag.entries()[0])
	_screen.open(_cabinet, _roster)
	var box := _screen.bag_boxes().box_for(bag)
	var texts: Array[String] = []
	for label in box.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	assert_has(texts, "Invalid")
	assert_has(texts, "1 more to travel")
	var travel := _screen.bag_boxes().travel_button(bag)
	assert_eq(travel.text, "✈ Travelling")
	assert_false(travel.disabled)
	travel.pressed.emit()
	assert_false(bag.travelling)


func test_choosing_bags_on_the_ring_opens_the_screen() -> void:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	realm.cursor.aim_at(Vector2i(2, -6))
	realm.open_ring_under_cursor()
	realm.action_ring.chosen.emit(&"bags")
	assert_true(realm.cabinet_screen.is_open())
	assert_eq(realm.cabinet_screen.page, &"bags")
	assert_true(realm.is_modal_open())


func test_cancel_closes_the_screen() -> void:
	_screen.open(_cabinet, _roster)
	watch_signals(_screen)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	_screen._input(event)
	assert_false(_screen.is_open())
	assert_signal_emitted(_screen, "closed")
