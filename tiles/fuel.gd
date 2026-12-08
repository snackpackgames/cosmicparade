class_name Fuel
extends GameData
## The fuel slot: it sets the atmosphere and is consumed, never recorded on a tile.

@export var fuel_name: String
@export var atmosphere: Atmosphere.Kind = Atmosphere.Kind.OXIDATION
