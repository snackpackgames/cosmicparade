extends GutTest
## The summon picker: one row per met spirit, each with a Summon button the circle may refuse.
## https://github.com/snackpackgames/cosmicparade/issues/278

const PICKER_SCENE := preload("res://ui/summon_picker/summon_picker.tscn")

var _stock: SpiritStock
var _circle: SpiritCircle


func before_each() -> void:
	var roster: SpiritRoster = load(SpiritRoster.PLACEHOLDER_PATH)
	var rules: SpiritRules = load(SpiritRules.DEFAULT_PATH)
	_stock = SpiritStock.starting(roster, rules)
	_circle = SpiritCircle.new(roster, rules, _stock)


func _record(spirit_name: String) -> SpiritRecord:
	for record in _circle.records:
		if record.definition.spirit_name == spirit_name:
			return record
	return null


func _picker() -> SummonPicker:
	var picker: SummonPicker = add_child_autofree(PICKER_SCENE.instantiate())
	await wait_frames(1)
	picker.open(_circle, _stock)
	return picker


func test_the_header_reads_the_arrangements_held() -> void:
	var picker := await _picker()
	assert_true(picker.is_open())
	assert_eq(picker.lines()[0], "Summon burns 1 flower arrangement · 2 held")


func test_only_met_spirits_get_a_row() -> void:
	_record("Moss Warden").state = SpiritRecord.State.VISITING
	var picker := await _picker()
	assert_has(picker.lines(), "Moss Warden · Visiting · Bond I")
	assert_not_null(picker.summon_button(_record("Moss Warden")))
	assert_null(picker.summon_button(_record("Cairn Owl")))
	assert_false(picker.summon_button(_record("Moss Warden")).disabled)


func test_a_refused_summon_is_disabled_with_its_reason() -> void:
	var warden := _record("Moss Warden")
	warden.state = SpiritRecord.State.AWAY
	_stock.arrangements = 0
	var picker := await _picker()
	assert_has(picker.lines(), "Moss Warden · Away · Bond I")
	var button := picker.summon_button(warden)
	assert_true(button.disabled)
	assert_eq(button.tooltip_text, "No flower arrangement")


func test_pressing_summon_chooses_and_closes() -> void:
	var warden := _record("Moss Warden")
	warden.state = SpiritRecord.State.AWAY
	var picker := await _picker()
	watch_signals(picker)
	picker.summon_button(warden).pressed.emit()
	assert_signal_emitted_with_parameters(picker, "chosen", [warden])
	assert_false(picker.is_open())


func test_cancel_closes_it() -> void:
	var picker := await _picker()
	watch_signals(picker)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	picker._input(event)
	assert_false(picker.is_open())
	assert_signal_emitted(picker, "closed")
