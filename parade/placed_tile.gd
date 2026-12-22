class_name PlacedTile
extends RefCounted
## A tile standing on the parade ground, and what the pageant has done to it so far (#348, #360).
## https://github.com/snackpackgames/cosmicparade/issues/360

var tile: Tile
var hex: Vector2i
var front_up := true
var flips := 0
## Set by a blessing: the tile's effects reach one step further until it returns to the bag.
var boosted := false
## How far its clay domains reach; -1 projects nothing.
var projection_steps := -1
## The roots this tile has laid; they end when it turns.
var guards: Array[RootGuard] = []


static func create(new_tile: Tile, new_hex: Vector2i) -> PlacedTile:
	var placed := PlacedTile.new()
	placed.tile = new_tile
	placed.hex = new_hex
	return placed


## A tile returns to the bag after its second flip.
func is_leaving() -> bool:
	return flips >= 2
