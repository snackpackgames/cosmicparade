class_name TileColours
extends RefCounted
## Colours for a tile's rim, reusing the influence-effect colour of each domain.

static func domain_name(kind: Domain.Kind) -> String:
	return Domain.Kind.keys()[kind].capitalize()


static func domain(kind: Domain.Kind) -> Color:
	return InfluenceEffect.colour_of(kind)
