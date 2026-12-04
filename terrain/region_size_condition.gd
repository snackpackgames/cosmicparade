class_name RegionSizeCondition
extends SpawnCondition
## The inside region has at least `minimum` interior hexes.

@export var minimum := 1


func holds(seam: SeamContext) -> bool:
	return seam.region_interior_size >= minimum


func describe() -> String:
	return "region interior >= %d" % minimum
