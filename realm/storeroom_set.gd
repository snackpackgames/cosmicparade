class_name StoreroomSet
extends GameData
## The pieces a Storeroom starts with, and how many of each. `pieces` and `amounts` are parallel
## and in display order. The Altar is never listed: it is never stowed (README → Altar).
## https://github.com/snackpackgames/cosmicparade/issues/325

@export var pieces: Array[PieceDefinition] = []
@export var amounts: Array[int] = []
