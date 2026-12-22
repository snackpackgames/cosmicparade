class_name ParadeTile
extends Node3D
## A placed tile on the parade ground: the tiles' own `TileView`, scaled up to fill a parade hex,
## lying on the space's top face up or face down.

const SCALE := 1.6

var _placed: PlacedTile
var _front_up := true

@onready var _view: TileView = $TileView


func _ready() -> void:
	_view.scale = Vector3.ONE * SCALE
	_view.position.y = ParadeSpace.TOP + TileView.THICKNESS * SCALE / 2.0
	if _placed != null:
		_apply()


## `front_up` is the face to show, when it is not the tile's current one: a replayed beat shows
## the face it happened on.
func show_placed(placed: PlacedTile, front_up: Variant = null) -> void:
	_placed = placed
	_front_up = placed.front_up if front_up == null else front_up
	if is_node_ready():
		_apply()


func is_front_up() -> bool:
	return _front_up


## Turns the tile over in `seconds`. The returned tween is already running.
func turn(front_up: bool, seconds: float) -> Tween:
	_front_up = front_up
	var tween := create_tween()
	tween.tween_property(_view, "rotation:x", 0.0 if front_up else PI, maxf(seconds, 0.001))
	tween.tween_callback(_view.set_face_up.bind(front_up))
	return tween


func _apply() -> void:
	_view.show_tile(_placed.tile)
	_view.set_face_up(_front_up)
