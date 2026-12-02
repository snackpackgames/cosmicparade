class_name WingAttachRule
extends CarryRule
## A wing's carry rule: it must land edge-adjacent to the board and on none of it. A wing is
## board, so it asks nothing of the ground and names no requirement; a refusal marks the whole
## figure, because the whole figure is what is wrong with the siting.
## https://github.com/snackpackgames/cosmicparade/issues/53
## https://github.com/snackpackgames/cosmicparade/issues/62

var _geometry: RealmGeometry
var _shape: WingShape


func _init(geometry: RealmGeometry, shape: WingShape) -> void:
	_geometry = geometry
	_shape = shape


## The origin is where the shape's offset (0, 0) lands, which is the wing's anchor.
func judge(hexes: Array[Vector2i], orientation: int, origin: Vector2i) -> CarryVerdict:
	if _geometry.can_attach(_shape, orientation, origin):
		return CarryVerdict.new(true)
	return CarryVerdict.new(false, hexes)
