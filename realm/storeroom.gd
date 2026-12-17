class_name Storeroom
extends RefCounted
## The furniture and shrines the player owns but has not placed, counted per definition with no
## capacity. Owned by `Realm`; the Inventory menu browses it (#325, #327).
## https://github.com/snackpackgames/cosmicparade/issues/324

## Fires once per successful `add`, `take` or `refill`, never on a refused `take`.
signal changed

var _order: Array[PieceDefinition] = []
var _counts: Dictionary[PieceDefinition, int] = {}


static func starting(storeroom_set: StoreroomSet) -> Storeroom:
	var storeroom := Storeroom.new()
	storeroom.refill(storeroom_set)
	return storeroom


func count(definition: PieceDefinition) -> int:
	return _counts.get(definition, 0)


## Whether the Storeroom keeps this definition at all: listed by a set, or added since.
func holds(definition: PieceDefinition) -> bool:
	return _counts.has(definition)


func add(definition: PieceDefinition, amount: int = 1) -> void:
	_list(definition)
	_counts[definition] = count(definition) + amount
	changed.emit()


## Takes one. False, changing nothing, when there are none left.
func take(definition: PieceDefinition) -> bool:
	if count(definition) <= 0:
		return false
	_counts[definition] = count(definition) - 1
	changed.emit()
	return true


func total() -> int:
	var sum := 0
	for amount: int in _counts.values():
		sum += amount
	return sum


## A copy, in order of first listing.
func entries() -> Array[PieceDefinition]:
	return _order.duplicate()


## Each listed definition goes back to its set amount; everything else is left alone.
func refill(storeroom_set: StoreroomSet) -> void:
	for i in storeroom_set.pieces.size():
		var definition := storeroom_set.pieces[i]
		_list(definition)
		_counts[definition] = storeroom_set.amounts[i]
	changed.emit()


func _list(definition: PieceDefinition) -> void:
	if not _order.has(definition):
		_order.append(definition)
