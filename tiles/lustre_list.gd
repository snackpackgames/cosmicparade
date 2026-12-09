class_name LustreList
extends GameData
## The lustres one spirit offers. Kept apart from the spirit so no .tres refers to itself
## in a cycle.

@export var spirit: SpiritDefinition
@export var lustres: Array[Lustre] = []


func unlocked(bond_tier: int) -> Array[Lustre]:
	var result: Array[Lustre] = []
	for lustre in lustres:
		if lustre.tier <= bond_tier:
			result.append(lustre)
	return result


func highest_tier() -> int:
	var highest := 0
	for lustre in lustres:
		highest = maxi(highest, lustre.tier)
	return highest
