class_name SitingRule
extends CarryRule
## A board piece's carry rule: siting first, then its criteria, judged against the board as it
## will be with the piece's own zone on it. The zone is asked of the piece at the hexes judged,
## so a fed vessel counts toward its own criteria and an empty one adds nothing.
## https://github.com/snackpackgames/cosmicparade/issues/41
## https://github.com/snackpackgames/cosmicparade/issues/134

var _state: RealmState
var _criteria: Array[PlacementCriterion]
var _piece: BoardPiece


func _init(state: RealmState, criteria: Array[PlacementCriterion], piece: BoardPiece) -> void:
	_state = state
	_criteria = criteria
	_piece = piece


func judge(hexes: Array[Vector2i], _orientation: int, _origin: Vector2i) -> CarryVerdict:
	return PlacementRules.judge(hexes, _criteria, _piece.zone_over(hexes), _state)


func requirements() -> Array[CarryRequirement]:
	var result: Array[CarryRequirement] = []
	result.assign(_criteria)
	return result
