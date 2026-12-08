extends GutTest

var _roster: TileRoster


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)


func test_a_new_stock_holds_the_starting_amounts() -> void:
	var stock := MaterialStock.starting(_roster)
	for clay in _roster.clays:
		assert_eq(stock.count(clay), 8)
	for glaze in _roster.glazes:
		assert_eq(stock.count(glaze), 8)
	for fuel in _roster.fuels:
		assert_eq(stock.count(fuel), 12)


func test_take_at_zero_refuses() -> void:
	var stock := MaterialStock.starting(_roster)
	var clay := _roster.clays[0]
	stock.add(clay, -8)
	assert_false(stock.take(clay))
	assert_eq(stock.count(clay), 0)


func test_take_uses_one() -> void:
	var stock := MaterialStock.starting(_roster)
	assert_true(stock.take(_roster.fuels[0]))
	assert_eq(stock.count(_roster.fuels[0]), 11)


func test_an_unknown_item_counts_zero() -> void:
	assert_eq(MaterialStock.new().count(_roster.clays[0]), 0)


func test_refill_restores_starting_amounts() -> void:
	var stock := MaterialStock.starting(_roster)
	stock.take(_roster.glazes[0])
	stock.add(_roster.fuels[0], -12)
	stock.refill(_roster)
	assert_eq(stock.count(_roster.glazes[0]), 8)
	assert_eq(stock.count(_roster.fuels[0]), 12)
