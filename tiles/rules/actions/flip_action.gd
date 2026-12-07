class_name FlipAction
extends TileEffect
## Flips each matching tile.


func glyph_name() -> StringName:
	return &"flip"


func _verb_phrase() -> String:
	return _targets("Flip")
