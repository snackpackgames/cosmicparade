extends GutTest
## The results panel: how the pageant ended, the dice landing one at a time, then Sail home.

const OUTCOME := PageantResult.Outcome
const RESULTS_SCENE := preload("res://ui/pageant_results/pageant_results.tscn")

var _roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)
var _sailed := [0]


func _results() -> PageantResults:
	var results: PageantResults = RESULTS_SCENE.instantiate()
	results.die_seconds = 0.5
	add_child_autofree(results)
	_sailed = [0]
	results.sail_home.connect(func() -> void: _sailed[0] += 1)
	return results


func _face(kind: RewardFace.Kind, amount: int) -> RewardFace:
	var face := RewardFace.new()
	face.kind = kind
	face.amount = amount
	return face


func _result(outcome: OUTCOME, objective_met: bool, dice: Array[RewardDie]) -> PageantResult:
	var result := PageantResult.new()
	result.outcome = outcome
	result.score = 22
	result.tier = RewardTier.new()
	result.tier.tier_name = "Silver"
	result.clean_percent = 78.4
	result.rounds = 6
	result.objective_met = objective_met
	result.dice = dice
	return result


func _adherents(amount: int) -> RewardDie:
	return RewardDie.new(_face(RewardFace.Kind.ADHERENTS, amount))


func _clay(amount: int) -> RewardDie:
	return RewardDie.new(_face(RewardFace.Kind.CLAY, amount), _roster.clays[0])


func _click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


func test_a_cleansed_ground_with_its_objective_reads_four_dice() -> void:
	var results := _results()
	var dice: Array[RewardDie] = [_adherents(3), _adherents(2), _clay(2), _adherents(1)]
	results.open(_result(OUTCOME.CLEANSED, true, dice))
	results.finish()
	assert_eq(results.lines().slice(0, 4), [
		"The ground is cleansed!",
		"Cleansed 78% in 6 rounds",
		"Score 22 · Silver tier",
		"4 dice: 1 base + 2 cleanse + 1 objective",
	])


func test_the_rounds_running_out_reads_one_die() -> void:
	var results := _results()
	results.open(_result(OUTCOME.ROUND_LIMIT, false, [_adherents(2)] as Array[RewardDie]))
	assert_eq(results.lines().slice(0, 4), [
		"The rounds ran out",
		"Cleansed 78% in 6 rounds",
		"Score 22 · Silver tier",
		"1 die: 1 base",
	])


func test_withdrawing_with_the_objective_met_reads_two_dice() -> void:
	var results := _results()
	var dice: Array[RewardDie] = [_adherents(2), _clay(1)]
	results.open(_result(OUTCOME.WITHDREW, true, dice))
	assert_eq(results.lines()[0], "You withdrew")
	assert_eq(results.lines()[3], "2 dice: 1 base + 1 objective")


func test_dice_land_in_order_one_per_die_seconds() -> void:
	var results := _results()
	var dice: Array[RewardDie] = [_adherents(3), _clay(2), _adherents(1)]
	results.open(_result(OUTCOME.CLEANSED, false, dice))
	assert_eq(results.landed(), ["3 adherents"] as Array[String], "the first lands at once")
	results._process(0.4)
	assert_eq(results.landed().size(), 1, "not yet a die's time")
	results._process(0.1)
	assert_eq(results.landed(), ["3 adherents", "2 %s" % _roster.clays[0].clay_name])
	results._process(0.5)
	assert_eq(results.landed(), [
		"3 adherents", "2 %s" % _roster.clays[0].clay_name, "1 adherents"
	] as Array[String])
	assert_true(results.is_rolling(), "the last die still has its time")


func test_the_summary_and_sail_home_appear_only_after_the_last_die() -> void:
	var results := _results()
	var dice: Array[RewardDie] = [_adherents(3), _clay(2)]
	results.open(_result(OUTCOME.CLEANSED, false, dice))
	results._process(0.5)
	assert_false(results.sail_button.visible)
	assert_does_not_have(results.lines(), "+3 adherents, 2 %s" % _roster.clays[0].clay_name)
	results._process(0.5)
	assert_false(results.is_rolling())
	assert_true(results.sail_button.visible)
	assert_eq(results.sail_button.text, "Sail home")
	assert_eq(results.lines()[-1], "+3 adherents, 2 %s" % _roster.clays[0].clay_name)


func test_a_click_during_the_roll_lands_every_die_and_sails_nowhere() -> void:
	var results := _results()
	var dice: Array[RewardDie] = [_adherents(3), _clay(2), _adherents(1)]
	results.open(_result(OUTCOME.CLEANSED, false, dice))
	results._gui_input(_click())
	assert_false(results.is_rolling())
	assert_eq(results.landed().size(), 3)
	assert_true(results.sail_button.visible)
	assert_eq(_sailed[0], 0)


func test_sail_home_is_heard_once_even_pressed_twice() -> void:
	var results := _results()
	results.open(_result(OUTCOME.ROUND_LIMIT, false, [_adherents(2)] as Array[RewardDie]))
	results.finish()
	results.sail_button.pressed.emit()
	results.sail_button.pressed.emit()
	assert_eq(_sailed[0], 1)


func test_it_opens_shown_and_starts_hidden() -> void:
	var results := _results()
	assert_false(results.is_open())
	results.open(_result(OUTCOME.ROUND_LIMIT, false, [_adherents(2)] as Array[RewardDie]))
	assert_true(results.is_open())
	assert_true(results.visible)


func test_a_click_on_the_panel_itself_lands_the_dice() -> void:
	var results := _results()
	var dice: Array[RewardDie] = [_adherents(3), _clay(2), _adherents(1)]
	results.open(_result(OUTCOME.CLEANSED, false, dice))
	await wait_process_frames(2)
	var click := _click()
	click.position = results.panel_rect().get_center()
	assert_true(results.is_rolling(), "still rolling before the click")
	results.get_viewport().push_input(click)
	assert_false(results.is_rolling())
