class_name CarriableSpec
extends GameData
## The authored shape of a carriable thing: its footprint, the hex it is grabbed by, the criteria
## its placement must satisfy and how many orientations it turns through.

@export var shape: Footprint.Shape = Footprint.Shape.SINGLE
@export var anchor := Vector2i.ZERO
@export var criteria: Array[PlacementCriterion] = []
@export var orientation_count := 6
