class_name BlessAction
extends TileEffect
## Lustre-only: when the tile returns to the bag, it leaves a blessing on its hex, and the next tile
## placed there reaches one step further (#360).
## https://github.com/snackpackgames/cosmicparade/issues/360


func glyph_name() -> StringName:
	return &"bless"


func lustre_only() -> bool:
	return true


func _sentence(_spirit_name: String) -> String:
	return "Leave a blessing here when this tile returns."
