extends GutTest
## The fruit stock: whole fruit and the spare parades that merge back into them.


func _plum() -> Fruit:
	var fruit := Fruit.new()
	fruit.fruit_name = "test plum"
	fruit.lasts = 3
	return fruit


func _stock(fruit: Fruit) -> FruitStock:
	return FruitStock.starting([fruit] as Array[Fruit], 4)


func test_a_whole_fruit_offers_its_full_duration() -> void:
	var plum := _plum()
	var stock := _stock(plum)
	assert_eq(stock.take_for_offer(plum), 3)
	assert_eq(stock.whole(plum), 3)


func test_spare_parades_merge_into_a_whole_fruit() -> void:
	var plum := _plum()
	var stock := _stock(plum)
	stock.give_back(plum, 2)
	stock.give_back(plum, 2)
	assert_eq(stock.whole(plum), 5)
	assert_eq(stock.spare(plum), 1)


func test_with_no_whole_fruit_the_spare_is_offered() -> void:
	var plum := _plum()
	var stock := FruitStock.starting([plum] as Array[Fruit], 0)
	stock.give_back(plum, 2)
	assert_eq(stock.whole(plum), 0)
	assert_true(stock.can_offer(plum))
	assert_eq(stock.take_for_offer(plum), 2)
	assert_eq(stock.spare(plum), 0)


func test_nothing_to_offer() -> void:
	var plum := _plum()
	var stock := FruitStock.starting([plum] as Array[Fruit], 0)
	assert_eq(stock.take_for_offer(plum), 0)
	assert_false(stock.can_offer(plum))


func test_refill_restores_whole_fruit_and_clears_spare() -> void:
	var plum := _plum()
	var stock := _stock(plum)
	stock.take_for_offer(plum)
	stock.give_back(plum, 2)
	stock.refill([plum] as Array[Fruit], 4)
	assert_eq(stock.whole(plum), 4)
	assert_eq(stock.spare(plum), 0)


func test_fruits_keep_the_order_they_were_given() -> void:
	var first := _plum()
	var second := _plum()
	var stock := FruitStock.starting([first, second] as Array[Fruit], 1)
	assert_eq(stock.fruits(), [first, second] as Array[Fruit])
