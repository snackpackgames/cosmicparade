class_name RewardText
extends RefCounted
## Words for a roll's payout.


static func item_name(item: GameData) -> String:
	if item is Clay:
		return (item as Clay).clay_name
	if item is Glaze:
		return (item as Glaze).glaze_name
	if item is Fuel:
		return (item as Fuel).fuel_name
	return ""


static func line(adherents: int, materials: Dictionary[GameData, int]) -> String:
	var parts: Array[String] = []
	if adherents > 0:
		parts.append("+%d adherents" % adherents)
	for item in materials:
		parts.append("%d %s" % [materials[item], item_name(item)])
	return ", ".join(parts)
