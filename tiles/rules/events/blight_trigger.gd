class_name BlightTrigger
extends TileTrigger
## Flips when the blight reaches a space in the place: during the blight's step, a hex there becomes
## blighted (#351). `whose` is ignored.
## https://github.com/snackpackgames/cosmicparade/issues/349
## https://github.com/snackpackgames/cosmicparade/issues/351


func glyph_name() -> StringName:
	return &"blight"


func _clause() -> String:
	if where.reach == TileWhere.Reach.ADJACENT:
		return "the blight reaches an adjacent space"
	return "the blight reaches a space" + TilePhrase.reach(where)
