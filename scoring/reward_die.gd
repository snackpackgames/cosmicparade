class_name RewardDie
extends RefCounted
## The outcome of one die: the face it landed on and, for a material face, the item it pays.

var face: RewardFace
## Null for an adherents face.
var item: GameData


func _init(rolled_face: RewardFace, rolled_item: GameData = null) -> void:
	face = rolled_face
	item = rolled_item
