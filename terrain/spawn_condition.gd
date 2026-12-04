class_name SpawnCondition
extends GameData
## One AND-ed requirement a terrain feature places on a seam. Reads domains and depth only.


func holds(_seam: SeamContext) -> bool:
	return true


func describe() -> String:
	return "always"
