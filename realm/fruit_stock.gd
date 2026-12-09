class_name FruitStock
extends RefCounted
## The player's fruit: whole fruit, plus spare parades left over from offerings pulled out early.
## Spare parades merge back into a whole fruit once they reach the fruit's `lasts`.
## https://github.com/snackpackgames/cosmicparade/issues/272

var _order: Array[Fruit] = []
var _whole: Dictionary[Fruit, int] = {}
var _spare: Dictionary[Fruit, int] = {}


static func starting(fruits: Array[Fruit], amount: int) -> FruitStock:
	var stock := FruitStock.new()
	stock.refill(fruits, amount)
	return stock


func whole(fruit: Fruit) -> int:
	return _whole.get(fruit, 0)


func spare(fruit: Fruit) -> int:
	return _spare.get(fruit, 0)


func can_offer(fruit: Fruit) -> bool:
	return whole(fruit) > 0 or spare(fruit) > 0


## The parades the offering carries: a whole fruit's full duration, else all the spare. 0 when
## there is nothing to offer.
func take_for_offer(fruit: Fruit) -> int:
	if whole(fruit) > 0:
		_whole[fruit] = whole(fruit) - 1
		return fruit.lasts
	var parades := spare(fruit)
	_spare[fruit] = 0
	return parades


func give_back(fruit: Fruit, parades: int) -> void:
	if not _order.has(fruit):
		_order.append(fruit)
	var pooled := spare(fruit) + parades
	if fruit.lasts > 0:
		_whole[fruit] = whole(fruit) + pooled / fruit.lasts
		pooled = pooled % fruit.lasts
	_spare[fruit] = pooled


func refill(fruits: Array[Fruit], amount: int) -> void:
	for fruit in fruits:
		if not _order.has(fruit):
			_order.append(fruit)
		_whole[fruit] = amount
		_spare[fruit] = 0


func fruits() -> Array[Fruit]:
	return _order.duplicate()
