class_name MaterialStock
extends RefCounted
## The clays, glazes and fuels the player holds, as counts per item. A placeholder until a
## real economy exists (#227).

var _counts: Dictionary[GameData, int] = {}


static func starting(roster: TileRoster) -> MaterialStock:
	var stock := MaterialStock.new()
	stock.refill(roster)
	return stock


func count(item: GameData) -> int:
	return _counts.get(item, 0)


func take(item: GameData) -> bool:
	if count(item) <= 0:
		return false
	_counts[item] = count(item) - 1
	return true


func add(item: GameData, amount: int) -> void:
	_counts[item] = count(item) + amount


## The debug refill: every roster item goes back to its starting amount.
func refill(roster: TileRoster) -> void:
	for clay in roster.clays:
		_counts[clay] = roster.starting_clay
	for glaze in roster.glazes:
		_counts[glaze] = roster.starting_glaze
	for fuel in roster.fuels:
		_counts[fuel] = roster.starting_fuel
