extends GutTest

const FOREST := Domain.Kind.FOREST
const STONE := Domain.Kind.STONE


func _condition(minimums: Dictionary[int, int]) -> AttractionCondition:
	var plum := Fruit.new()
	plum.fruit_name = "Moss Plum"
	var condition := AttractionCondition.new()
	condition.fruits = [plum]
	condition.minimums = minimums
	return condition


func test_attraction_condition() -> void:
	var forest := _condition({FOREST: 1})
	assert_true(forest.meets({FOREST: 1}))
	var both := _condition({FOREST: 1, STONE: 1})
	assert_false(both.meets({FOREST: 1}))
	assert_true(both.meets({FOREST: 2, STONE: 1}))
	assert_false(forest.meets({}))


func test_it_accepts_only_its_fruit() -> void:
	var condition := _condition({FOREST: 1})
	assert_true(condition.accepts(condition.fruits[0]))
	assert_false(condition.accepts(Fruit.new()))


func test_it_describes_fruit_then_minimums_in_domain_order() -> void:
	assert_eq(_condition({STONE: 1, FOREST: 1}).describe(), "Moss Plum · Forest ≥ 1 and Stone ≥ 1")
