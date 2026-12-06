class_name MeldTrigger
extends TileTrigger
## Flips when a meld forms. `whose` is ignored.


func glyph_name() -> StringName:
	return &"meld"


func _clause() -> String:
	return "a meld forms" + TilePhrase.place(where)
