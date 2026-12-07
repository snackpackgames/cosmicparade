class_name FlipsTrigger
extends TileTrigger
## Flips when a matching tile flips.


func glyph_name() -> StringName:
	return &"flips"


func _clause() -> String:
	return _tile_clause(" flips")
