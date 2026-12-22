class_name DrawnTile
extends Node3D
## The drawn tile in hand: it rides the targeted hex of the parade lattice, a little above the
## ground, and carries itself through the carry verb as one hex with one orientation.

## How high the tile in hand floats above a space's top.
const LIFT := 0.5

var tile: Tile

@onready var carriable: Carriable = $Carriable
@onready var _view: TileView = $TileView


func _ready() -> void:
	_view.scale = Vector3.ONE * ParadeTile.SCALE
	_view.position.y = ParadeSpace.TOP + LIFT
	carriable.held.connect(_on_held)
	if tile != null:
		_view.show_tile(tile)


## Before `add_child`: the tile, and the rules that judge where it may go.
func configure(new_tile: Tile, rules: Array[CarryRule]) -> void:
	tile = new_tile
	$Carriable.configure([Vector2i.ZERO] as Array[Vector2i], 1, rules)


# Placed on the parade lattice, never the cursor's own position, which is on the realm's.
func _on_held(hexes: Array[Vector2i], _verdict: CarryVerdict) -> void:
	position = ParadeLattice.center_of(hexes[0])
