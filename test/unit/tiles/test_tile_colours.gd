extends GutTest


func test_the_rim_colour_is_the_influence_effect_colour() -> void:
	var expected: Color = load("res://data/realm/influence_effect/forest.tres").color
	assert_eq(TileColours.domain(Domain.Kind.FOREST), expected)
