class_name TileThumbnail
extends SubViewportContainer
## A tile drawn in its own world, for UI panels. Renders once, except a lustred front, which
## keeps rendering so the wash moves.

const WORKBENCH := 240
const CATALOGUE := 110
const SHELF := 40

@export var edge: int = CATALOGUE:
	set(value):
		edge = value
		_apply_edge()

@onready var _viewport: SubViewport = $SubViewport
@onready var _view: TileView = $SubViewport/TileView


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_edge()


func show_tile(tile: Tile, front: bool = true) -> void:
	_view.show_tile(tile)
	_view.set_face_up(front)
	var animated := front and tile.lustre != null
	_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if animated else SubViewport.UPDATE_ONCE
	)


func view() -> TileView:
	return _view


func _apply_edge() -> void:
	if not is_node_ready():
		return
	custom_minimum_size = Vector2(edge, edge)
	_viewport.size = Vector2i(edge, edge)
