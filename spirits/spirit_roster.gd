class_name SpiritRoster
extends GameData
## The authored set of spirits, their lustre lists and the gifts. The lists live here, not on
## the spirit, so no .tres refers to itself in a cycle.

const PLACEHOLDER_PATH := "res://data/spirits/spirit_roster/placeholder.tres"

@export var spirits: Array[SpiritDefinition] = []
@export var lustre_lists: Array[LustreList] = []
@export var gifts: Array[Gift] = []


func lustre_list_for(spirit: SpiritDefinition) -> LustreList:
	for list in lustre_lists:
		if list.spirit == spirit:
			return list
	return null
