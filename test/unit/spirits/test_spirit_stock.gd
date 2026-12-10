extends GutTest
## The spirit stock: gifts, flower arrangements and the seeds departing visitors leave.
## https://github.com/snackpackgames/cosmicparade/issues/273

var _roster: SpiritRoster
var _rules: SpiritRules


func before_each() -> void:
	_roster = load(SpiritRoster.PLACEHOLDER_PATH)
	_rules = load(SpiritRules.DEFAULT_PATH)


func _moss_plum() -> Fruit:
	return load("res://data/realm/fruit/moss_plum.tres")


func test_starting_stock() -> void:
	var stock := SpiritStock.starting(_roster, _rules)
	for gift in _roster.gifts:
		assert_eq(stock.gifts(gift), 5)
	assert_eq(stock.arrangements, 2)
	assert_eq(stock.seeds(_moss_plum()), 0)


func test_taking_stops_at_zero() -> void:
	var stock := SpiritStock.starting(_roster, _rules)
	var gift: Gift = _roster.gifts[0]
	stock.arrangements = 1
	assert_true(stock.take_arrangement())
	assert_false(stock.take_arrangement())
	assert_eq(stock.arrangements, 0)
	for i in 5:
		assert_true(stock.take_gift(gift))
	assert_false(stock.take_gift(gift))
	assert_eq(stock.gifts(gift), 0)


func test_stock_refill_leaves_seeds() -> void:
	var stock := SpiritStock.starting(_roster, _rules)
	var gift: Gift = _roster.gifts[0]
	stock.take_gift(gift)
	stock.take_arrangement()
	stock.add_seed(_moss_plum())
	stock.add_seed(_moss_plum())
	stock.refill(_roster, _rules)
	assert_eq(stock.gifts(gift), 5)
	assert_eq(stock.arrangements, 2)
	assert_eq(stock.seeds(_moss_plum()), 2)
