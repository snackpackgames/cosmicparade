class_name Vessel
extends Node
## What a shrine holds right now. Runtime state, never authored: a spec is shared by every
## instance and what is in a vessel is per-placement.
## https://github.com/snackpackgames/cosmicparade/issues/135

var offering: Fruit


func holds_offering() -> bool:
	return offering != null


func accept_offering(fruit: Fruit) -> void:
	offering = fruit


func empty() -> void:
	offering = null
