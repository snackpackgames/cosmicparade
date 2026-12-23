extends GutTest
## The pageant's sidebar: everything the player reads in a turn, and the buttons that act (#357).

const KIND := PageantEvent.Kind

var _roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)
var _sidebar: ParadeSidebar
var _pageant: Pageant


func _bag(count := 12) -> BagSnapshot:
	var bag := BagSnapshot.new()
	bag.bag_name = "Test bag"
	for i in count:
		bag.tiles.append(ParadeTestTiles.tile([Domain.Kind.FOREST]))
	return bag


func _bind(count := 12) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	_pageant = Pageant.new(
		load(ParadeGround.FIRST_PATH), [_bag(count)] as Array[BagSnapshot], _roster, rng
	)
	_pageant.choose_bag(0)
	_pageant.choose_objective(0)
	_sidebar = autofree(ParadeSidebar.new())
	add_child(_sidebar)
	_sidebar.bind(_pageant)


func _has(text: String) -> bool:
	return _sidebar.texts().has(text)


func test_the_round_and_cleanse_readouts() -> void:
	_bind()
	assert_true(_has("Round 1 of 10"), str(_sidebar.texts()))
	assert_true(_has("Cleansed %d%% (target 75%%)" % int(_pageant.board.clean_percent())))
	assert_almost_eq(_sidebar.meter.value, _pageant.board.clean_percent(), 0.001)
	assert_eq(_sidebar.meter.target, 75.0)


func test_the_score_names_its_tier_and_the_next() -> void:
	_bind()
	assert_true(_has("Score 0 · Bronze (Silver at 15)"), str(_sidebar.texts()))


func test_the_top_tier_names_no_next() -> void:
	_bind()
	_pageant.score.points = 40
	_sidebar.refresh()
	assert_true(_has("Score 40 · Gold"))


func test_every_demand_with_its_points_and_times_paid() -> void:
	_bind()
	for demand in _pageant.demands:
		assert_true(_has("%s  +%d  ×0" % [demand.structure.describe(), demand.points]))


func test_the_objective_with_its_die_and_a_tick_once_met() -> void:
	_bind()
	var text := _pageant.score.objective.objective_text
	assert_true(_has("%s · +1 die" % text))
	_pageant.score.objective_met = true
	_sidebar.refresh()
	assert_true(_has("✓ %s · +1 die" % text))


func test_the_blight_s_next_step() -> void:
	_bind()
	assert_true(_has("The blight spreads to %d spaces next" % _pageant.next_blight().size()))


func test_the_draw_lists_three_rows_and_the_bag() -> void:
	_bind()
	assert_true(_has("Drawn (bag 12 / 12)"))
	assert_eq(_sidebar.rows().size(), 3)


func test_an_empty_bag_says_so() -> void:
	_bind(0)
	assert_true(_has("Your bag is empty"))
	assert_eq(_sidebar.rows().size(), 0)


func test_inspecting_shows_a_row_and_clears() -> void:
	_bind()
	assert_true(_has("Hover a tile to read it"))
	_sidebar.inspect(PlacedTile.create(ParadeTestTiles.tile([Domain.Kind.STONE]), Vector2i.ZERO))
	assert_not_null(_sidebar.inspect_row())
	assert_eq(_sidebar.inspect_row().lines()[0], "Stone")
	assert_false(_has("Hover a tile to read it"))
	_sidebar.inspect(null)
	assert_null(_sidebar.inspect_row())
	assert_true(_has("Hover a tile to read it"))


func test_each_button_emits_its_signal() -> void:
	_bind()
	watch_signals(_sidebar)
	_sidebar.rows()[1].pressed.emit()
	assert_signal_emitted_with_parameters(_sidebar, "tile_chosen", [1])
	_sidebar.pass_button.pressed.emit()
	assert_signal_emitted(_sidebar, "pass_pressed")
	_sidebar.withdraw_button.pressed.emit()
	assert_signal_emitted(_sidebar, "withdraw_pressed")


func test_disabling_disables_every_button() -> void:
	_bind()
	_sidebar.set_enabled(false)
	assert_true(_sidebar.pass_button.disabled)
	assert_true(_sidebar.withdraw_button.disabled)
	for row in _sidebar.rows():
		assert_true(row.disabled)
	_sidebar.set_enabled(true)
	assert_false(_sidebar.pass_button.disabled)


func test_a_paid_event_steps_the_shown_score_until_refresh() -> void:
	_bind()
	var demand := _pageant.demands[0]
	var paid := PageantEvent.of(KIND.PAID)
	paid.text = demand.structure.describe()
	paid.amount = demand.points
	_sidebar.hear(paid)
	assert_true(_has("%s  +%d  ×1" % [paid.text, demand.points]), str(_sidebar.texts()))
	assert_true(_sidebar.texts()[2].begins_with("Score %d" % demand.points))
	_sidebar.refresh()
	assert_true(_has("%s  +%d  ×0" % [paid.text, demand.points]))
	assert_true(_has("Score 0 · Bronze (Silver at 15)"))


func test_the_panel_stops_the_mouse_and_has_the_sidebar_width() -> void:
	_bind()
	assert_eq(_sidebar.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_eq(_sidebar.custom_minimum_size.x, float(Parade.SIDEBAR_WIDTH))


func _landing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var second := _bag(5)
	second.bag_name = "Second bag"
	_pageant = Pageant.new(
		load(ParadeGround.FIRST_PATH), [_bag(), second] as Array[BagSnapshot], _roster, rng
	)
	_sidebar = autofree(ParadeSidebar.new())
	add_child(_sidebar)
	_sidebar.bind(_pageant)


func test_choosing_a_bag_shows_the_demands_the_ground_and_one_button_per_bag() -> void:
	_landing()
	for demand in _pageant.demands:
		assert_true(_has("%s  +%d" % [demand.structure.describe(), demand.points]))
	assert_true(_has("The blight spreads 2 spaces a round · 10 rounds · cleanse 75%"))
	assert_true(_has("Pick a bag"))
	var texts: Array = _sidebar.choices().map(func(button: Button) -> String: return button.text)
	assert_eq(texts, ["Test bag · 12 tiles", "Second bag · 5 tiles"])
	assert_false(_sidebar.pass_button.is_visible_in_tree())
	assert_false(_sidebar.withdraw_button.is_visible_in_tree())
	assert_false(_has("Round 0 of 10"))


func test_a_bag_button_emits_its_index() -> void:
	_landing()
	watch_signals(_sidebar)
	_sidebar.choices()[1].pressed.emit()
	assert_signal_emitted_with_parameters(_sidebar, "bag_chosen", [1])


func test_choosing_an_objective_offers_each_one() -> void:
	_landing()
	_pageant.choose_bag(0)
	_sidebar.refresh()
	assert_true(_has("Pick an objective (+1 die)"))
	assert_false(_has("Pick a bag"))
	var texts: Array = _sidebar.choices().map(func(button: Button) -> String: return button.text)
	var offers := _pageant.objective_offers.map(
		func(objective: Objective) -> String: return objective.objective_text
	)
	assert_eq(texts, offers)
	assert_false(_sidebar.pass_button.is_visible_in_tree())
	watch_signals(_sidebar)
	_sidebar.choices()[2].pressed.emit()
	assert_signal_emitted_with_parameters(_sidebar, "objective_chosen", [2])


func test_the_turn_shows_no_landing() -> void:
	_bind()
	assert_eq(_sidebar.choices().size(), 0)
	assert_false(_has("Pick a bag"))
	assert_true(_sidebar.pass_button.is_visible_in_tree())


func test_long_lines_wrap_inside_the_sidebar_width() -> void:
	_landing()
	await wait_process_frames(2)
	assert_eq(_sidebar.size.x, float(Parade.SIDEBAR_WIDTH))


func test_a_turn_fits_the_sidebar_width() -> void:
	_bind()
	_sidebar.inspect(PlacedTile.create(ParadeTestTiles.tile([Domain.Kind.STONE]), Vector2i.ZERO))
	await wait_process_frames(2)
	assert_eq(_sidebar.size.x, float(Parade.SIDEBAR_WIDTH))
