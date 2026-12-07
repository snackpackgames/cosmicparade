class_name ProjectAction
extends TileEffect
## Projects this tile's domain influence. Influence has no owner or kinship, so
## `whose` must stay any/any.


func glyph_name() -> StringName:
	return &"project"


func is_valid() -> bool:
	if not super.is_valid():
		return false
	return whose.owner == TileWhose.Owner.ANY and whose.kinship == TileWhose.Kinship.ANY


func _verb_phrase() -> String:
	var text := "Project this tile's domain influence"
	match where.reach:
		TileWhere.Reach.ADJACENT:
			text += " onto adjacent tiles"
		TileWhere.Reach.WITHIN:
			text += " within %d steps" % where.steps
		TileWhere.Reach.ANYWHERE:
			text += " anywhere"
	return text
