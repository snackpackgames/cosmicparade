class_name Lustre
extends GameData
## A permanent, front-face-only ability granted by a spirit at a bond tier.

@export var lustre_name: String
@export var tier: int = 1
@export var ability: TileEffect
@export var spirit: SpiritDefinition


func describe() -> String:
	return ability.describe(spirit.spirit_name)
