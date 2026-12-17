extends GutTest
## Offering fruit at a shrine and pulling it out again, through the fruit picker.

const FRUIT_PICKER := preload("res://ui/fruit_picker/fruit_picker.tscn")
const SHRINE := preload("res://data/realm/shrine/plain_shrine.tres")
const MOSS_PLUM := preload("res://data/realm/fruit/moss_plum.tres")
const EMBER_FIG := preload("res://data/realm/fruit/ember_fig.tres")

var _redraws := [0]


func _shrine() -> BoardPiece:
	return autofree(BoardPiece.create(SHRINE, RealmState.new(RealmGeometry.new())))


func _offerings(picker: FruitPicker = null) -> ShrineOfferings:
	_redraws[0] = 0
	var fruits: Array[Fruit] = [MOSS_PLUM, EMBER_FIG]
	return ShrineOfferings.new(
		FruitStock.starting(fruits, 1), fruits, picker, func() -> void: _redraws[0] += 1
	)


func test_offering_takes_the_fruit_and_redraws() -> void:
	var offerings := _offerings()
	var shrine := _shrine()
	offerings.offer(shrine, MOSS_PLUM)
	assert_eq(shrine.vessel().offering, MOSS_PLUM)
	assert_eq(offerings.stock.whole(MOSS_PLUM), 0)
	assert_eq(_redraws[0], 1)


func test_offering_with_none_left_does_nothing() -> void:
	var offerings := _offerings()
	offerings.offer(_shrine(), MOSS_PLUM)
	var shrine := _shrine()
	offerings.offer(shrine, MOSS_PLUM)
	assert_false(shrine.vessel().holds_offering())
	assert_eq(_redraws[0], 1)


func test_offering_at_a_full_shrine_swaps_and_gives_the_old_one_back() -> void:
	var offerings := _offerings()
	var shrine := _shrine()
	offerings.offer(shrine, MOSS_PLUM)
	offerings.offer(shrine, EMBER_FIG)
	assert_eq(shrine.vessel().offering, EMBER_FIG)
	assert_eq(offerings.stock.whole(MOSS_PLUM), 1)


func test_pulling_out_gives_the_offering_back_and_empties_it() -> void:
	var offerings := _offerings()
	var shrine := _shrine()
	offerings.offer(shrine, MOSS_PLUM)
	assert_eq(offerings.pull_out_refusal(shrine), "")
	offerings.pull_out(shrine)
	assert_false(shrine.vessel().holds_offering())
	assert_eq(offerings.stock.whole(MOSS_PLUM), 1)
	assert_eq(offerings.pull_out_refusal(shrine), RealmRing.EMPTY_VESSEL)


func test_a_fruit_chosen_in_the_picker_is_offered_at_its_shrine() -> void:
	var picker: FruitPicker = add_child_autofree(FRUIT_PICKER.instantiate())
	var offerings := _offerings(picker)
	var shrine := _shrine()
	offerings.open_picker(shrine)
	assert_true(picker.is_open())
	picker.chosen.emit(EMBER_FIG)
	assert_eq(shrine.vessel().offering, EMBER_FIG)
	assert_false(picker.is_open())
