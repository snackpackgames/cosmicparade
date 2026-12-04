class_name VoidCondition
extends SpawnCondition
## The outside of the seam is off the board.


func holds(seam: SeamContext) -> bool:
	return not seam.outside_on_board


func describe() -> String:
	return "outside is the void"
