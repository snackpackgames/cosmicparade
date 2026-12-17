extends GutTest
## https://github.com/snackpackgames/cosmicparade/issues/332

const PLACEHOLDER := "res://data/realm/storeroom_set/placeholder.tres"


func test_the_placeholder_set_is_three_of_each_furniture_piece_and_two_shrines() -> void:
	var storeroom_set: StoreroomSet = load(PLACEHOLDER)
	var expected: Array[PieceDefinition] = [
		load("res://data/realm/furniture/mushroom_stool.tres"),
		load("res://data/realm/furniture/fern_bench.tres"),
		load("res://data/realm/furniture/standing_stone.tres"),
		load("res://data/realm/shrine/plain_shrine.tres"),
	]
	assert_eq(storeroom_set.pieces, expected)
	assert_eq(storeroom_set.amounts, [3, 3, 3, 2] as Array[int])


func test_the_altar_is_never_in_the_set() -> void:
	var storeroom_set: StoreroomSet = load(PLACEHOLDER)
	assert_false(storeroom_set.pieces.has(load("res://data/realm/altar/altar.tres")))
