class_name GroundRule
extends CarryRule
## The parade ground's one carry rule: a tile goes only on a free hex of the ground (#352).
## https://github.com/snackpackgames/cosmicparade/issues/352

var _pageant: Pageant


func _init(pageant: Pageant) -> void:
	_pageant = pageant


func judge(hexes: Array[Vector2i], _orientation: int, _origin: Vector2i) -> CarryVerdict:
	var failing: Array[Vector2i] = []
	for hex in hexes:
		if not _pageant.can_place(hex):
			failing.append(hex)
	return CarryVerdict.new(failing.is_empty(), failing)
