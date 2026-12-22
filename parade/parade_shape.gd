class_name ParadeShape
extends RefCounted
## A small space between hexes on the parade ground: a square between two neighbours, or a
## triangle where three meet. It only shows effects; it is never a place (#346).
## https://github.com/snackpackgames/cosmicparade/issues/346

## Two hexes for a square, three for a triangle, in hex order.
var hexes: Array[Vector2i] = []


static func create(shape_hexes: Array[Vector2i]) -> ParadeShape:
	var shape := ParadeShape.new()
	shape.hexes = ParadeLattice.in_order(shape_hexes)
	return shape


func is_triangle() -> bool:
	return hexes.size() == 3
