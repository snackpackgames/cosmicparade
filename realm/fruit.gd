class_name Fruit
extends GameData
## A placeholder offering: a name and the one domain it carries. What an offering buys is M4 and
## growing it is M2/M4, so nothing else lives here. Stands in the way the authored furniture do.
## https://github.com/snackpackgames/cosmicparade/issues/75

@export var fruit_name: String = ""
@export var domain: Domain.Kind = Domain.Kind.FOREST

## How many parades an offering of this fruit lasts before its vessel empties.
@export var lasts: int = 3
