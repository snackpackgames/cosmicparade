class_name BagStatus
extends RefCounted
## How a bag stands against the cabinet right now: ready, short of what it lists, or
## invalid below the minimum (#224).

enum State { READY, SHORT, INVALID }

var state: State = State.READY
var owned: int = 0
var listed: int = 0
## Tile key to the copies the bag lists beyond what the cabinet holds.
var missing: Dictionary[String, int] = {}
var _missing_tiles: Dictionary[String, Tile] = {}


## The state as the screens print it.
func state_name() -> String:
	match state:
		State.SHORT:
			return "Short"
		State.INVALID:
			return "Invalid"
	return "Ready"


func missing_tiles() -> Array[Tile]:
	var keys: Array = _missing_tiles.keys()
	keys.sort()
	var result: Array[Tile] = []
	for key: String in keys:
		result.append(_missing_tiles[key])
	return result
