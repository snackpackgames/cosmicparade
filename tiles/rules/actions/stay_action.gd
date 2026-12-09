class_name StayAction
extends TileEffect
## Lustre-only: the tile stays on the board instead of returning.


func glyph_name() -> StringName:
	return &"stay"


func lustre_only() -> bool:
	return true


func _sentence(_spirit_name: String) -> String:
	return "Stay on the board instead of returning."
