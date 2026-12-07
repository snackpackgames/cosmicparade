class_name PlacedTrigger
extends TileTrigger
## Flips when a matching tile is placed.


func glyph_name() -> StringName:
	return &"placed"


func _clause() -> String:
	return _tile_clause(" is placed")
