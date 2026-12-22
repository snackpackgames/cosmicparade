extends GutTest


func test_radius_three_is_181_spaces() -> void:
	var hexes := ParadeLattice.hexes(3)
	var shapes := ParadeLattice.shapes(hexes)
	var triangles := shapes.filter(func(shape: ParadeShape) -> bool: return shape.is_triangle())
	assert_eq(hexes.size(), 37)
	assert_eq(shapes.size(), 144)
	assert_eq(triangles.size(), 54)


func test_every_pair_in_a_shape_is_adjacent() -> void:
	for shape in ParadeLattice.shapes(ParadeLattice.hexes(3)):
		for i in shape.hexes.size():
			for j in range(i + 1, shape.hexes.size()):
				assert_eq(HexCoordinates.distance(shape.hexes[i], shape.hexes[j]), 1)


func test_hexes_are_in_order() -> void:
	var expected: Array[Vector2i] = [
		Vector2i(-1, 0),
		Vector2i(-1, 1),
		Vector2i(0, -1),
		Vector2i(0, 0),
		Vector2i(0, 1),
		Vector2i(1, -1),
		Vector2i(1, 0),
	]
	assert_eq(ParadeLattice.hexes(1), expected)


func test_small_shapes_have_unit_edges() -> void:
	var shapes := ParadeLattice.shapes(ParadeLattice.hexes(1))
	var square: ParadeShape = shapes.filter(
		func(shape: ParadeShape) -> bool: return not shape.is_triangle()
	)[0]
	var triangle: ParadeShape = shapes.filter(
		func(shape: ParadeShape) -> bool: return shape.is_triangle()
	)[0]
	_assert_unit_loop(ParadeLattice.corners_of(square), 4)
	_assert_unit_loop(ParadeLattice.corners_of(triangle), 3)


func test_squares_come_first_and_each_kind_is_in_order() -> void:
	var shapes := ParadeLattice.shapes(ParadeLattice.hexes(2))
	var seen_triangle := false
	for i in shapes.size():
		seen_triangle = seen_triangle or shapes[i].is_triangle()
		assert_true(not seen_triangle or shapes[i].is_triangle(), "squares before triangles")
		assert_eq(shapes[i].hexes, ParadeLattice.in_order(shapes[i].hexes))
		if i > 0 and shapes[i].is_triangle() == shapes[i - 1].is_triangle():
			assert_true(_before(shapes[i - 1].hexes, shapes[i].hexes), "ordered by hexes")


func _assert_unit_loop(corners: PackedVector3Array, count: int) -> void:
	assert_eq(corners.size(), count)
	for i in corners.size():
		var edge := corners[i].distance_to(corners[(i + 1) % corners.size()])
		assert_almost_eq(edge, 1.0, 0.001)


func _before(first: Array[Vector2i], second: Array[Vector2i]) -> bool:
	for i in first.size():
		if first[i] != second[i]:
			return first[i] < second[i]
	return false
