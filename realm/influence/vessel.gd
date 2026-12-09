class_name Vessel
extends Node
## What a shrine holds right now. Runtime state, never authored: a spec is shared by every
## instance and what is in a vessel is per-placement.
## https://github.com/snackpackgames/cosmicparade/issues/135

var offering: Fruit
var parades_left: int = 0


func holds_offering() -> bool:
	return offering != null


## `parades` of -1 means the fruit's full duration.
func accept_offering(fruit: Fruit, parades: int = -1) -> void:
	offering = fruit
	parades_left = fruit.lasts if parades < 0 else parades


## One parade passes. True when the offering lapsed and the vessel emptied.
func count_down() -> bool:
	if offering == null:
		return false
	parades_left -= 1
	if parades_left > 0:
		return false
	empty()
	return true


func empty() -> void:
	offering = null
	parades_left = 0
