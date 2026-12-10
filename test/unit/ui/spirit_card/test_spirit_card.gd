extends GutTest
## The docked spirit card: its state, bond and gifts, and an outline's hint.
## https://github.com/snackpackgames/cosmicparade/issues/277

const CARD_SCENE := preload("res://ui/spirit_card/spirit_card.tscn")
const ROSTER := preload("res://data/spirits/spirit_roster/placeholder.tres")
const RULES := preload("res://data/spirits/spirit_rules/default.tres")

var _stock: SpiritStock
var _circle: SpiritCircle


func before_each() -> void:
	_stock = SpiritStock.starting(ROSTER, RULES)
	_circle = SpiritCircle.new(ROSTER, RULES, _stock)


func _warden() -> SpiritRecord:
	return _circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))


func _sun_daisy() -> Gift:
	return load("res://data/spirits/gift/sun_daisy.tres")


func _card() -> SpiritCard:
	var card: SpiritCard = add_child_autofree(CARD_SCENE.instantiate())
	await wait_frames(1)
	return card


func _visiting() -> SpiritRecord:
	var record := _warden()
	record.state = SpiritRecord.State.VISITING
	return record


func test_a_visitor_card() -> void:
	var card := await _card()
	card.show_record(_visiting(), _circle, _stock, ROSTER)
	assert_true(card.is_open())
	var lines := card.lines()
	assert_has(lines, "Moss Warden")
	assert_has(lines, "Visiting")
	assert_has(lines, "Bond  I")
	assert_has(lines, "0% of the way to tier II")
	for line in lines:
		assert_false(line.begins_with("✦ Lustres"), "a visitor has no lustre line")


func test_a_summoned_card_shows_lustres() -> void:
	var card := await _card()
	var record := _warden()
	record.state = SpiritRecord.State.SUMMONED
	record.summon_left = 3
	card.show_record(record, _circle, _stock, ROSTER)
	assert_has(card.lines(), "Summoned · 3 parades left")
	assert_has(card.lines(), "✦ Lustres this parade: 1 of 1 (at the Altar)")


func test_one_parade_left_is_singular() -> void:
	var card := await _card()
	var record := _warden()
	record.state = SpiritRecord.State.SUMMONED
	record.summon_left = 1
	card.show_record(record, _circle, _stock, ROSTER)
	assert_has(card.lines(), "Summoned · 1 parade left")


func test_progress_reads_partway_and_at_the_top() -> void:
	var card := await _card()
	var record := _visiting()
	record.bond = 50
	card.show_record(record, _circle, _stock, ROSTER)
	assert_has(card.lines(), "50% of the way to tier II")
	record.bond = 300
	card.show_record(record, _circle, _stock, ROSTER)
	assert_has(card.lines(), "Bond  III")
	assert_has(card.lines(), "Highest tier reached")


func test_unknown_tastes_read_question_marks_until_given() -> void:
	var card := await _card()
	var record := _visiting()
	card.show_record(record, _circle, _stock, ROSTER)
	assert_has(card.lines(), "?  Sun Daisy")
	assert_has(card.lines(), "???")
	assert_eq(_circle.give(record, _sun_daisy()), "")
	card.show_record(record, _circle, _stock, ROSTER)
	assert_has(card.lines(), "♥ Sun Daisy")
	assert_has(card.lines(), "Loved")


func test_give_buttons_read_the_stock() -> void:
	var card := await _card()
	card.show_record(_visiting(), _circle, _stock, ROSTER)
	var button := card.give_button(_sun_daisy())
	assert_eq(button.text, "Give (%d)" % RULES.starting_gifts)
	assert_false(button.disabled)


func test_a_give_button_asks_for_its_gift() -> void:
	var card := await _card()
	card.show_record(_visiting(), _circle, _stock, ROSTER)
	watch_signals(card)
	card.give_button(_sun_daisy()).pressed.emit()
	assert_signal_emitted_with_parameters(card, "give_requested", [_sun_daisy()])


func test_give_once_per_parade() -> void:
	var card := await _card()
	var record := _visiting()
	_circle.give(record, _sun_daisy())
	card.show_record(record, _circle, _stock, ROSTER)
	for gift: Gift in ROSTER.gifts:
		var button := card.give_button(gift)
		assert_true(button.disabled)
		assert_eq(button.tooltip_text, "Gifted this parade")
	assert_has(card.lines(), "Gifted this parade ✓")


func test_without_gifts_there_are_no_give_buttons() -> void:
	var card := await _card()
	card.show_record(_visiting(), _circle, _stock, ROSTER, false)
	assert_null(card.give_button(_sun_daisy()))


func test_an_outline_card() -> void:
	var card := await _card()
	var hint := (
		"Something waits past the north-west shrine. "
		+ "Its fruit is right; the ground around the shrine isn't, yet."
	)
	card.show_outline(hint)
	assert_eq(card.lines(), PackedStringArray(["An outline at the realm's edge", hint]))


func test_cancel_closes_it() -> void:
	var card := await _card()
	card.show_record(_visiting(), _circle, _stock, ROSTER)
	watch_signals(card)
	var event := InputEventAction.new()
	event.action = &"realm_cancel"
	event.pressed = true
	card._input(event)
	assert_false(card.is_open())
	assert_signal_emitted(card, "closed")
