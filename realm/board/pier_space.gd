@tool
class_name PierSpace
extends HexSpace
## A hex of the Mooring's pier: a thin plank deck with open space under it, where a board hex is a
## stone prism down to the board's base. It is still a `HexSpace` -- on `realm_space`, carrying its
## board `hex`, rising with its influence (`adr/0014`) -- so nothing that picks, carries or reads
## the board can tell a pier hex from any other. What holds the deck up is the `Mooring`'s posts.
##
## The scene is `hex_space.tscn`'s, node for node, so the inherited `@onready` references find
## their faces: the lid wears the plank deck and the riser, scaled to `DECK_THICKNESS`, its edge.
## https://github.com/snackpackgames/cosmicparade/issues/285

## How thick the deck is, from its top face down to its underside.
const DECK_THICKNESS := 0.15


## How far the deck's boards are turned for a pier at `steps`, so they run along its stem:
## `Vector2.rotated` by this carries the stem onto the texture's +V.
static func deck_turn_for(steps: int) -> float:
	return steps * PI / 3.0


func _ready() -> void:
	if Engine.is_editor_hint() and get_tree().edited_scene_root == self:
		configure(Vector2i.ZERO, BoardMaterial.create_pier_deck(), BoardMaterial.create_pier_edge(),
				Vector2i.ZERO)
		set_depth(0)


## Lays the deck's boards along a pier at `steps`.
func configure_deck(steps: int) -> void:
	_lid.set_instance_shader_parameter("deck_turn", deck_turn_for(steps))


## The deck rises with its depth like any hex; only its wall and its collider stop at the deck's
## underside instead of reaching the board's base.
func set_depth(depth: int) -> void:
	_depth = depth
	_top_height = Elevation.height_for_depth(depth)
	position.y = _top_height
	_riser.scale.y = DECK_THICKNESS / RISER_HEIGHT
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for offset in HexCoordinates.corner_offsets():
		points.append(offset)
		points.append(offset + Vector3(0.0, -DECK_THICKNESS, 0.0))
	shape.points = points
	_collision_shape.shape = shape
