class_name CarryRule
extends RefCounted
## One judge of a carry target. A `Carriable` asks its rules in order and the first refusal
## decides. The base allows everything and names no requirements.


func judge(_hexes: Array[Vector2i], _orientation: int, _origin: Vector2i) -> CarryVerdict:
	return CarryVerdict.new(true)


## The requirements this rule can refuse for, for display while carrying.
func requirements() -> Array[CarryRequirement]:
	return [] as Array[CarryRequirement]
