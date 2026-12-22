extends GutTest

const KIND := PageantEvent.Kind
const OUTCOME := PageantResult.Outcome

var roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)


func _ground(cleanse_target := 75) -> ParadeGround:
	var ground: ParadeGround = (load(ParadeGround.FIRST_PATH) as ParadeGround).duplicate()
	ground.cleanse_target = cleanse_target
	return ground


func _bag(count := 12, parts := {}) -> BagSnapshot:
	var bag := BagSnapshot.new()
	bag.bag_name = "Test bag"
	for i in count:
		bag.tiles.append(ParadeTestTiles.tile([Domain.Kind.FOREST], parts))
	return bag


func _pageant(bag := _bag(), ground := _ground(), seed_value := 1) -> Pageant:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return Pageant.new(ground, [bag] as Array[BagSnapshot], roster, rng)


func _started(bag := _bag(), ground := _ground()) -> Pageant:
	var pageant := _pageant(bag, ground)
	pageant.choose_bag(0)
	pageant.choose_objective(0)
	return pageant


func _kinds(log: Array[PageantEvent]) -> Array:
	return log.map(func(event: PageantEvent) -> KIND: return event.kind)


func _blighted(pageant: Pageant) -> int:
	var board := pageant.board
	return board.hexes.filter(func(hex: Vector2i) -> bool: return board.is_blighted(hex)).size()


func test_landing_offers_three_of_each() -> void:
	var pageant := _pageant()
	assert_eq(pageant.demands.size(), 3)
	assert_eq(pageant.objective_offers.size(), 3)
	for i in 3:
		assert_eq(pageant.demands.count(pageant.demands[i]), 1)
		assert_eq(pageant.objective_offers.count(pageant.objective_offers[i]), 1)
	assert_eq(pageant.phase, Pageant.Phase.CHOOSE_BAG)
	assert_eq(pageant.choose_objective(0), [] as Array[PageantEvent])
	assert_false(pageant.choose_bag(1))
	assert_true(pageant.choose_bag(0))
	assert_eq(pageant.phase, Pageant.Phase.CHOOSE_OBJECTIVE)
	assert_eq(pageant.bag_total, 12)
	pageant.choose_objective(1)
	assert_eq(pageant.phase, Pageant.Phase.TURN)
	assert_eq(pageant.score.objective, pageant.objective_offers[1])


func test_the_blight_moves_before_the_first_draw() -> void:
	var pageant := _pageant()
	pageant.choose_bag(0)
	var log := pageant.choose_objective(0)
	assert_eq(_blighted(pageant), 20)
	assert_eq(pageant.drawn.size(), 3)
	assert_eq(pageant.round_number, 1)
	assert_eq(_kinds(log).front(), KIND.ROUND_STARTED)
	assert_eq(_kinds(log).back(), KIND.DRAWN)
	assert_eq(log.back().amount, 3)


func test_placing_returns_the_rest() -> void:
	var bag := _bag()
	var pageant := _started(bag)
	var log := pageant.place(0, Vector2i.ZERO)
	assert_has(_kinds(log), KIND.PLACED)
	assert_eq(pageant.tiles_in_bag(), 11)
	assert_eq(bag.tiles.size(), 12)
	assert_eq(pageant.round_number, 2)


func test_a_taken_hex_refuses() -> void:
	var pageant := _started()
	pageant.place(0, Vector2i.ZERO)
	var drawn := pageant.drawn.duplicate()
	assert_false(pageant.can_place(Vector2i.ZERO))
	assert_false(pageant.can_place(Vector2i(4, 0)))
	assert_eq(pageant.place(0, Vector2i.ZERO), [] as Array[PageantEvent])
	assert_eq(pageant.place(0, Vector2i(4, 0)), [] as Array[PageantEvent])
	assert_eq(pageant.place(3, Vector2i(1, 0)), [] as Array[PageantEvent])
	assert_eq(pageant.round_number, 2)
	assert_eq(pageant.drawn, drawn)


func test_passing_uses_a_round() -> void:
	var pageant := _started()
	pageant.pass_turn()
	assert_eq(pageant.round_number, 2)
	assert_eq(pageant.tiles_in_bag(), 12)


func test_the_round_limit_withdraws() -> void:
	var pageant := _started()
	var log: Array[PageantEvent] = []
	for i in 10:
		log = pageant.pass_turn()
	assert_eq(pageant.phase, Pageant.Phase.ENDED)
	assert_eq(pageant.result.outcome, OUTCOME.ROUND_LIMIT)
	assert_eq(pageant.result.rounds, 10)
	assert_eq(pageant.result.dice.size(), 1)
	assert_eq(_kinds(log).back(), KIND.ENDED)


func test_reaching_the_target_ends_at_once() -> void:
	var pageant := _started(_bag(), _ground(40))
	pageant.pass_turn()
	assert_eq(pageant.result.outcome, OUTCOME.CLEANSED)
	assert_eq(pageant.result.rounds, 1)
	assert_eq(pageant.result.dice.size(), 3)
	assert_almost_eq(pageant.result.clean_percent, 100.0 * 17 / 37, 0.01)


func test_withdrawing_ends_with_the_base_die() -> void:
	var pageant := _started()
	var log := pageant.withdraw()
	assert_eq(_kinds(log), [KIND.ENDED])
	assert_eq(pageant.result.outcome, OUTCOME.WITHDREW)
	assert_eq(pageant.result.dice.size(), 1)
	assert_not_null(pageant.result.tier)


func test_a_met_objective_adds_a_die() -> void:
	var pageant := _started()
	pageant.score.objective_met = true
	pageant.withdraw()
	assert_true(pageant.result.objective_met)
	assert_eq(pageant.result.dice.size(), 2)


func test_an_empty_bag_still_opens_rounds() -> void:
	var pageant := _started(_bag(1))
	pageant.place(0, Vector2i.ZERO)
	assert_eq(pageant.drawn, [] as Array[Tile])
	assert_eq(pageant.place(0, Vector2i(1, 0)), [] as Array[PageantEvent])
	var log := pageant.pass_turn()
	assert_eq(pageant.round_number, 3)
	assert_has(_kinds(log), KIND.BLIGHTED)


func test_a_returned_tile_is_drawn_again() -> void:
	var trigger := PlacedTrigger.new()
	trigger.where = ParadeTestTiles.place(TileWhere.Reach.ADJACENT)
	trigger.whose = ParadeTestTiles.whose()
	var pageant := _started(_bag(3, {"front_trigger": trigger, "back_trigger": trigger}))
	pageant.place(0, Vector2i(0, 0))
	pageant.place(0, Vector2i(1, 0))
	var log := pageant.place(0, Vector2i(0, 1))
	assert_has(_kinds(log), KIND.RETURNED)
	assert_null(pageant.board.tile_at(Vector2i(0, 0)))
	assert_eq(pageant.tiles_in_bag(), 1)


func test_nothing_acts_after_the_end() -> void:
	var pageant := _started()
	pageant.withdraw()
	var none := [] as Array[PageantEvent]
	assert_eq(pageant.place(0, Vector2i.ZERO), none)
	assert_eq(pageant.pass_turn(), none)
	assert_eq(pageant.withdraw(), none)
	assert_eq(pageant.choose_objective(0), none)
	assert_false(pageant.choose_bag(0))


func test_the_same_seed_plays_the_same() -> void:
	var bag := _bag()
	var first := _pageant(bag, _ground(), 5)
	var second := _pageant(bag, _ground(), 5)
	assert_eq(first.demands, second.demands)
	assert_eq(first.objective_offers, second.objective_offers)
	for pageant in [first, second]:
		pageant.choose_bag(0)
		pageant.choose_objective(0)
	assert_eq(first.drawn, second.drawn)


func test_demands_are_paid_into_the_log_after_their_cause() -> void:
	var pageant := _started()
	var burgeon: Demand = load("res://data/scoring/demand/burgeon.tres")
	pageant.score = PageantScore.new([burgeon] as Array[Demand])
	pageant.place(0, Vector2i(0, 0))
	var kinds := _kinds(pageant.place(0, Vector2i(1, 0)))
	var formed := kinds.find(KIND.BURGEON_FORMED)
	assert_ne(formed, -1)
	assert_eq(kinds[formed + 1], KIND.PAID)
	assert_eq(pageant.score.points, burgeon.points)
