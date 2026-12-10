class_name SpiritStock
extends RefCounted
## What the player holds for spirits: gifts, flower arrangements, and the seeds departing visitors
## leave behind. Fruit is the realm's own `FruitStock`.
## https://github.com/snackpackgames/cosmicparade/issues/273

var arrangements: int = 0

var _gifts: Dictionary[Gift, int] = {}
var _seeds: Dictionary[Fruit, int] = {}


static func starting(roster: SpiritRoster, rules: SpiritRules) -> SpiritStock:
	var stock := SpiritStock.new()
	stock.refill(roster, rules)
	return stock


## Gifts and arrangements back to their starting amounts. Seeds are earned, so they stay.
func refill(roster: SpiritRoster, rules: SpiritRules) -> void:
	for gift in roster.gifts:
		_gifts[gift] = rules.starting_gifts
	arrangements = rules.starting_arrangements


func gifts(gift: Gift) -> int:
	return _gifts.get(gift, 0)


func take_gift(gift: Gift) -> bool:
	if gifts(gift) <= 0:
		return false
	_gifts[gift] = gifts(gift) - 1
	return true


func take_arrangement() -> bool:
	if arrangements <= 0:
		return false
	arrangements -= 1
	return true


func seeds(fruit: Fruit) -> int:
	return _seeds.get(fruit, 0)


func add_seed(fruit: Fruit) -> void:
	_seeds[fruit] = seeds(fruit) + 1
