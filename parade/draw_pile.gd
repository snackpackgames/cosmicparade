class_name DrawPile
extends RefCounted
## The tiles a pageant can still draw: a copy of the chosen bag, so the bag itself never changes
## (#348). Tiles that return to the bag come back here.
## https://github.com/snackpackgames/cosmicparade/issues/348

var _tiles: Array[Tile] = []


func _init(tiles: Array[Tile]) -> void:
	_tiles = tiles.duplicate()


## Up to `count` tiles at random, fewer when fewer are left.
func draw(count: int, rng: RandomNumberGenerator) -> Array[Tile]:
	var drawn: Array[Tile] = []
	while drawn.size() < count and not _tiles.is_empty():
		drawn.append(_tiles.pop_at(rng.randi_range(0, _tiles.size() - 1)))
	return drawn


func put_back(tiles: Array[Tile]) -> void:
	_tiles.append_array(tiles)


func size() -> int:
	return _tiles.size()
