class_name TerrainFeature
extends GameData
## A feature that stands on a region seam: the conditions that make a seam qualify, and the scene
## that draws it. Conditions are AND-ed.

@export var feature_name := ""
@export var conditions: Array[SpawnCondition] = []
@export var scene: PackedScene
@export var spans_drop := false


func qualifies(seam: SeamContext) -> bool:
	return first_failure(seam) == null


## The first condition that does not hold, or null when the feature qualifies.
func first_failure(seam: SeamContext) -> SpawnCondition:
	for condition in conditions:
		if not condition.holds(seam):
			return condition
	return null
