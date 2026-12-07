class_name Glaze
extends GameData
## The glaze slot: it owns the front trigger, and its two variants differ in look and effect.

@export var glaze_name: String
@export var trigger: TileTrigger
@export var oxidation: GlazeVariant
@export var reduction: GlazeVariant


func variant(atmosphere: Atmosphere.Kind) -> GlazeVariant:
	return oxidation if atmosphere == Atmosphere.Kind.OXIDATION else reduction
