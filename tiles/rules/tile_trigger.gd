class_name TileTrigger
extends GameData
## When a tile flips: an event over a place and an owner. Abstract: the five events
## subclass it (ticket #216). Nothing evaluates a trigger yet; it only describes itself.

@export var where: TileWhere
@export var whose: TileWhose


func describe() -> String:
	return "Flips when " + _clause() + "."


func glyph_name() -> StringName:
	return &""


func is_valid() -> bool:
	return where != null and whose != null and where.reach != TileWhere.Reach.THIS_TILE


func _clause() -> String:
	return ""


func _tile_clause(verb: String) -> String:
	return (
		TilePhrase.with_article(TilePhrase.subject(where, whose, false))
		+ verb
		+ TilePhrase.reach(where)
	)
