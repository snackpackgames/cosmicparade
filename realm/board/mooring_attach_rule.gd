class_name MooringAttachRule
extends CarryRule
## The pier's carry rule: the geometry's siting rule for the Mooring, the one place a rule knows
## about the pier (adr/0015's exception). A refusal marks the whole pier, because the whole pier is
## what is wrong with the siting.
## https://github.com/snackpackgames/cosmicparade/issues/243

var _geometry: RealmGeometry


func _init(geometry: RealmGeometry) -> void:
	_geometry = geometry


## The origin is where the shape's offset (0, 0) lands, which is the pier's root.
func judge(hexes: Array[Vector2i], orientation: int, origin: Vector2i) -> CarryVerdict:
	if _geometry.can_moor(orientation, origin):
		return CarryVerdict.new(true)
	return CarryVerdict.new(false, hexes)
