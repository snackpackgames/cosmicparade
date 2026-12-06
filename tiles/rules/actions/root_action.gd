class_name RootAction
extends TileEffect
## Roots each matching tile.


func glyph_name() -> StringName:
	return &"root"


func _verb_phrase() -> String:
	return _targets("Root")
