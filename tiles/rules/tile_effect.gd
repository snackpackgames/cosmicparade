class_name TileEffect
extends GameData
## One thing a tile does: an action over a place and an owner, optionally repeated
## for each matching tile. Abstract: the five actions subclass it (ticket #216).
## Nothing evaluates an effect yet; it only describes itself.

@export var where: TileWhere
@export var whose: TileWhose
@export var for_each: TileTally


func describe(spirit_name: String = "") -> String:
	return _sentence(spirit_name)


func glyph_name() -> StringName:
	return &""


func lustre_only() -> bool:
	return false


func is_valid() -> bool:
	return where != null and whose != null


func _sentence(_spirit_name: String) -> String:
	return _verb_phrase() + TilePhrase.tally(for_each) + "."


func _verb_phrase() -> String:
	return ""


func _targets(verb: String) -> String:
	if where.reach == TileWhere.Reach.THIS_TILE:
		return verb + " this tile"
	return verb + " each " + TilePhrase.subject(where, whose, false) + TilePhrase.reach(where)
