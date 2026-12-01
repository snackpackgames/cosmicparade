extends GutTest

const SCENE := preload("res://realm/board/wing.tscn")
const TRIANGLE := preload("res://data/realm/wing_shape/triangle.tres")


func _wing(anchor: Vector2i, steps: int) -> Wing:
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(PlacedWing.new(TRIANGLE, steps, anchor))
	return node


func test_a_wing_sits_at_its_anchor() -> void:
	var node := _wing(Vector2i(5, -1), 0)
	var centre := HexCoordinates.center_of(Vector2i(5, -1))
	assert_almost_eq(node.position.x, centre.x, 0.0001)
	assert_almost_eq(node.position.z, centre.z, 0.0001)
	assert_almost_eq(node.position.y, 0.0, 0.0001, "height belongs to a hex, not a wing")


func test_a_wing_names_itself_after_its_figure() -> void:
	assert_eq(_wing(Vector2i.ZERO, 0).name, "Triangle", "the tree should read, not enumerate")


func test_a_wing_remembers_which_placed_wing_it_is() -> void:
	var placed := PlacedWing.new(TRIANGLE, 2, Vector2i(3, 1))
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(placed)
	assert_eq(node.wing, placed, "identity is how the board matches a wing to its node")
	assert_eq(node.anchor(), Vector2i(3, 1))
	assert_eq(node.drawn_at(), Vector2i(3, 1), "it is drawn where its wing is")


## A relocation re-anchors the same `PlacedWing`, so the wing moves before the node does. The
## board reads the gap to know the node has to follow.
func test_a_wing_knows_where_it_is_drawn_as_against_where_its_wing_has_gone() -> void:
	var placed := PlacedWing.new(TRIANGLE, 0, Vector2i(3, 1))
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(placed)
	placed.anchor = Vector2i(-2, 4)
	assert_eq(node.drawn_at(), Vector2i(3, 1), "the node has not moved yet")
	assert_eq(node.anchor(), Vector2i(-2, 4), "but its wing has")
	node.configure(placed)
	assert_eq(node.drawn_at(), Vector2i(-2, 4), "and now it has followed")
