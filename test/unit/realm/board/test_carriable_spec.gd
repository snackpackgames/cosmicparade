extends GutTest
## The authored carriable defaults.


func test_the_defaults_are_a_single_hex_turning_six_ways() -> void:
	var spec := CarriableSpec.new()
	assert_eq(spec.shape, Footprint.Shape.SINGLE)
	assert_eq(spec.anchor, Vector2i.ZERO)
	assert_eq(spec.criteria.size(), 0)
	assert_eq(spec.orientation_count, 6)
