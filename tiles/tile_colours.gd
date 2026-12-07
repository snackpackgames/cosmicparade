class_name TileColours
extends RefCounted
## Colours for a tile's rim, reusing the influence-effect colour of each domain.

const EFFECT_PATH := "res://data/realm/influence_effect/%s.tres"


static func domain_name(kind: Domain.Kind) -> String:
	return Domain.Kind.keys()[kind].capitalize()


static func domain(kind: Domain.Kind) -> Color:
	var effect: InfluenceEffect = load(EFFECT_PATH % Domain.Kind.keys()[kind].to_lower())
	return effect.color
