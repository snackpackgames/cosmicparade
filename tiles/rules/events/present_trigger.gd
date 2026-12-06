class_name PresentTrigger
extends TileTrigger
## Flips when `threshold` or more matching tiles are present.

@export var threshold: int = 3


func glyph_name() -> StringName:
	return &"present"


func is_valid() -> bool:
	return super.is_valid() and threshold >= 1


func _clause() -> String:
	return (
		"%d or more " % threshold
		+ TilePhrase.subject(where, whose, true)
		+ " are present"
		+ TilePhrase.reach(where)
	)
