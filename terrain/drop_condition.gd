class_name DropCondition
extends SpawnCondition
## The inside is higher than the on-board outside by at least `minimum` depth. Fails on the void.

@export var minimum := 1


func holds(seam: SeamContext) -> bool:
	return seam.outside_on_board and seam.inside_depth - seam.outside_depth >= minimum


func describe() -> String:
	return "drop >= %d" % minimum
