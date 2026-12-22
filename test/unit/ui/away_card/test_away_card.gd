extends GutTest
## The "While you were away" card.
## https://github.com/snackpackgames/cosmicparade/issues/359

const CARD_SCENE := preload("res://ui/away_card/away_card.tscn")


func _record(state: SpiritRecord.State) -> SpiritRecord:
	var record := SpiritRecord.new(load("res://data/spirits/spirit/moss_warden.tres"))
	record.state = state
	return record


func _card() -> AwayCard:
	var card: AwayCard = add_child_autofree(CARD_SCENE.instantiate())
	await wait_frames(1)
	return card


func test_the_lines_come_in_order() -> void:
	var card := await _card()
	var report := ParadeReport.new()
	report.met.append(_record(SpiritRecord.State.VISITING))
	report.returned.append(_record(SpiritRecord.State.VISITING))
	report.departed.append(_record(SpiritRecord.State.AWAY))
	report.summons_ended.append(_record(SpiritRecord.State.AWAY))
	report.lapsed.append(null)
	card.open("+5 adherents", report)
	var seed_name: String = report.departed[0].definition.parting_seed.fruit_name
	var name: String = report.met[0].definition.spirit_name
	assert_eq(card.lines(), [
		"+5 adherents",
		"%s came to visit for the first time" % name,
		"%s came back" % name,
		"%s left, and left a %s seed" % [name, seed_name],
		"%s's summon ended, and it went away" % name,
		"An offering ran out at a shrine",
	] as Array[String])


func test_an_empty_report_shows_only_the_rewards() -> void:
	var card := await _card()
	card.open("+5 adherents", ParadeReport.new())
	assert_eq(card.lines(), ["+5 adherents"] as Array[String])
	assert_true(card.is_open())
	card.close()
	assert_false(card.is_open())


func test_a_present_spirits_line_emits_and_an_absent_one_is_plain() -> void:
	var card := await _card()
	var present := _record(SpiritRecord.State.VISITING)
	var absent := _record(SpiritRecord.State.AWAY)
	var report := ParadeReport.new()
	report.met.append(present)
	report.departed.append(absent)
	card.open("", report)
	var chosen := []
	card.spirit_chosen.connect(func(record: SpiritRecord) -> void: chosen.append(record))
	var buttons := card.find_children("*", "Button", true, false).filter(
		func(b: Button) -> bool: return b.text != "Close")
	assert_eq(buttons.size(), 1)
	buttons[0].pressed.emit()
	assert_eq(chosen, [present])
