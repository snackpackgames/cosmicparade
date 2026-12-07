class_name Clay
extends GameData
## The clay slot: it sets a tile's domains and its back face (adr/0022, adr/0023).

@export var clay_name: String
@export var domains: Array[Domain.Kind] = []
@export var body_colour: Color
## Alpha 0 means the clay is not marbled.
@export var marble_colour: Color = Color(0, 0, 0, 0)
@export var effect: TileEffect
@export var trigger: TileTrigger


func domain_names() -> String:
	var names: Array[String] = []
	for kind in domains:
		names.append(TileColours.domain_name(kind))
	return " and ".join(names)
