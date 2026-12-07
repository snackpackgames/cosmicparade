class_name Lustre
extends GameData
## A permanent, front-face-only ability granted by an entity at a bond tier.

@export var lustre_name: String
@export var tier: int = 1
@export var ability: TileEffect
@export var entity: LustreEntity


func describe() -> String:
	return ability.describe(entity.entity_name)
