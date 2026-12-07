class_name BurgeonTrigger
extends TileTrigger
## Flips when a burgeon forms. `whose` is ignored.


func glyph_name() -> StringName:
	return &"burgeon"


func _clause() -> String:
	return "a burgeon forms" + TilePhrase.place(where)
