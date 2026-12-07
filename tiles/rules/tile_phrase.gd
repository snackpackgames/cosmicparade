class_name TilePhrase
extends RefCounted
## Builds the plain-language fragments every tile rule's `describe()` is made of (ticket #216).


static func subject(where: TileWhere, whose: TileWhose, plural: bool) -> String:
	var text := ""
	if where.reach == TileWhere.Reach.ADJACENT:
		text += "adjacent "
	match whose.owner:
		TileWhose.Owner.OWN:
			text += "own "
		TileWhose.Owner.RIVAL:
			text += "rival "
	text += "tiles" if plural else "tile"
	match whose.kinship:
		TileWhose.Kinship.SHARES:
			text += " that share its domain" if plural else " that shares its domain"
		TileWhose.Kinship.DIFFERS:
			text += " whose domains differ" if plural else " whose domain differs"
	return text


static func reach(where: TileWhere) -> String:
	match where.reach:
		TileWhere.Reach.WITHIN:
			return " within %d steps" % where.steps
		TileWhere.Reach.ANYWHERE:
			return " anywhere"
	return ""


static func place(where: TileWhere) -> String:
	if where.reach == TileWhere.Reach.ADJACENT:
		return " adjacent"
	return reach(where)


static func with_article(noun_phrase: String) -> String:
	if noun_phrase.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u"]:
		return "an " + noun_phrase
	return "a " + noun_phrase


static func tally(for_each: TileTally) -> String:
	if for_each == null:
		return ""
	return (
		" once for each " + subject(for_each.where, for_each.whose, false) + reach(for_each.where)
	)
