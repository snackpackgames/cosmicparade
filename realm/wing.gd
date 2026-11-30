class_name Wing
extends Node3D
## One wing on the board, as a node. The board used to hold every hex space as a flat pile;
## giving each wing its own node gives wing behaviour somewhere to live. The figure itself
## stays data in `WingShape` -- the scene authors no hexes, so there is one source of offsets.

## Identity is how the board matches a wing to its node.
var wing: PlacedWing


func configure(placed: PlacedWing) -> void:
	wing = placed
	# The node sits at the anchor so its hexes can be placed in wing-local space; height
	# belongs to each hex, not the wing.
	position = HexCoordinates.center_of(placed.anchor)
	name = placed.shape.shape_name.capitalize()


func anchor() -> Vector2i:
	return wing.anchor
