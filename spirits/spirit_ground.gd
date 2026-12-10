class_name SpiritGround
extends RefCounted
## What a roaming spirit knows of the realm: which hexes carry a domain, how high each stands, and
## where the board ends. A small adapter, so `spirits/` reads realm types and realm reads spirits
## only from the scene layer.
## https://github.com/snackpackgames/cosmicparade/issues/276

# `(x, -z)` angles of the six hex directions, by index into `HexCoordinates.DIRECTIONS`, and the
# compass word each is named.
const COMPASS_WORDS: Array[String] = [
	"south-east", "north-east", "north", "north-west", "south-west", "south"
]

var _board: RealmBoard
var _state: RealmState


func _init(board: RealmBoard, state: RealmState) -> void:
	_board = board
	_state = state


func hexes_of(domain: Domain.Kind) -> Array[Vector2i]:
	var zones := _state.zones()
	var result: Array[Vector2i] = []
	for hex in _board.hexes():
		if Elevation.zone_counts(hex, zones).has(domain):
			result.append(hex)
	return result


func all_hexes() -> Array[Vector2i]:
	return _board.hexes()


## The top of the hex's ground, 0 off the board.
func height_at(hex: Vector2i) -> float:
	var space := _board.hex_space(hex)
	if space == null:
		return 0.0
	return space.top_height()


## The first hex off the board walking out from the shrine, along the hex direction nearest the
## vector from the origin to the shrine.
func beyond_edge(shrine_hex: Vector2i) -> Vector2i:
	var step := HexCoordinates.DIRECTIONS[_direction_index(shrine_hex)]
	var hex := shrine_hex
	while _state.geometry.has_hex(hex):
		hex += step
	return hex


func compass(shrine_hex: Vector2i) -> String:
	return COMPASS_WORDS[_direction_index(shrine_hex)]


func _direction_index(shrine_hex: Vector2i) -> int:
	var centre := HexCoordinates.center_of(shrine_hex)
	var outward := Vector2(centre.x, -centre.z)
	var best := 0
	var best_dot := -INF
	for i in HexCoordinates.DIRECTIONS.size():
		var direction_centre := HexCoordinates.center_of(HexCoordinates.DIRECTIONS[i])
		var direction := Vector2(direction_centre.x, -direction_centre.z).normalized()
		var dot := outward.dot(direction)
		if dot > best_dot:
			best_dot = dot
			best = i
	return best
