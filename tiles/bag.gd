class_name Bag
extends RefCounted
## A named list of tiles to play with. It lists tiles and never moves them out of the cabinet
## (#223); the cabinet judges it.

var bag_name: String
var travelling := false
var _counts: Dictionary[String, int] = {}
var _tiles: Dictionary[String, Tile] = {}


func listed() -> int:
	var total := 0
	for key in _counts:
		total += _counts[key]
	return total


func listed_of(tile: Tile) -> int:
	return _counts.get(tile.key(), 0)


## One tile per listed key, sorted by key.
func entries() -> Array[Tile]:
	var keys: Array = _counts.keys()
	keys.sort()
	var result: Array[Tile] = []
	for key: String in keys:
		result.append(_tiles[key])
	return result


func list_one(tile: Tile) -> void:
	var key := tile.key()
	_counts[key] = _counts.get(key, 0) + 1
	_tiles[key] = tile


func unlist_one(tile: Tile) -> void:
	var key := tile.key()
	if not _counts.has(key):
		return
	_counts[key] -= 1
	if _counts[key] <= 0:
		_counts.erase(key)
		_tiles.erase(key)
