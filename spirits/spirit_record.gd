class_name SpiritRecord
extends RefCounted
## One spirit's standing in this realm: whether it is met, where it visits, its bond, and what
## this parade has already given it.
## https://github.com/snackpackgames/cosmicparade/issues/273

enum State { UNMET, VISITING, SUMMONED, AWAY }
enum Taste { NEUTRAL, LIKED, LOVED }

var definition: SpiritDefinition
var state: State = State.UNMET
var bond: int = 0
var discovered: Dictionary[Gift, bool] = {}
## The shrine that drew it. Kept through a summon, so an ended summon tries it first.
var shrine: BoardPiece = null
## The shrine whose fruit an unmet spirit wants, while its minimums are not yet met there.
var outline_shrine: BoardPiece = null
var summon_left: int = 0
var gifted_this_parade: bool = false
var lustres_used: int = 0


func _init(spirit: SpiritDefinition) -> void:
	definition = spirit


func is_met() -> bool:
	return state != State.UNMET


func is_present() -> bool:
	return state == State.VISITING or state == State.SUMMONED


## One word for where it stands, as the summon picker and the roster list it.
func state_word() -> String:
	match state:
		State.VISITING:
			return "Visiting"
		State.SUMMONED:
			return "Summoned"
		State.AWAY:
			return "Away"
	return "Not yet met"


func taste_of(gift: Gift) -> Taste:
	if gift in definition.loved:
		return Taste.LOVED
	if gift in definition.liked:
		return Taste.LIKED
	return Taste.NEUTRAL
