class_name Cabinet
extends RefCounted
## The tiles the player owns, as counts per tile key, and the named bags that list them.
## The cabinet has no capacity (#223).

signal changed

var rules: BagRules
var bags: Array[Bag] = []
var _counts: Dictionary[String, int] = {}
var _tiles: Dictionary[String, Tile] = {}


func _init(bag_rules: BagRules) -> void:
	rules = bag_rules


func add(tile: Tile, amount: int = 1) -> void:
	var key := tile.key()
	_counts[key] = _counts.get(key, 0) + amount
	_tiles[key] = tile
	changed.emit()


func take(tile: Tile) -> bool:
	var key := tile.key()
	if _counts.get(key, 0) <= 0:
		return false
	_counts[key] -= 1
	if _counts[key] <= 0:
		_counts.erase(key)
		_tiles.erase(key)
	changed.emit()
	return true


func count(tile: Tile) -> int:
	return _counts.get(tile.key(), 0)


## One representative tile per owned key, sorted by key.
func stacks() -> Array[Tile]:
	var keys: Array = _counts.keys()
	keys.sort()
	var result: Array[Tile] = []
	for key: String in keys:
		result.append(_tiles[key])
	return result


func total() -> int:
	var sum := 0
	for key in _counts:
		sum += _counts[key]
	return sum


func new_bag() -> Bag:
	var used: Dictionary[String, bool] = {}
	for bag in bags:
		used[bag.bag_name] = true
	var number := 1
	while used.has("Bag %d" % number):
		number += 1
	var bag := Bag.new()
	bag.bag_name = "Bag %d" % number
	bags.append(bag)
	changed.emit()
	return bag


func delete_bag(bag: Bag) -> void:
	bags.erase(bag)
	changed.emit()


func rename_bag(bag: Bag, new_name: String) -> void:
	var trimmed := new_name.strip_edges()
	if trimmed.is_empty():
		return
	bag.bag_name = trimmed
	changed.emit()


func add_refusal(bag: Bag, tile: Tile) -> String:
	if bag.listed() >= rules.max_size:
		return "This bag is full"
	var of_base := 0
	for entry in bag.entries():
		if entry.base_key() == tile.base_key():
			of_base += bag.listed_of(entry)
	if of_base >= rules.copy_cap:
		return "Copy cap reached"
	if bag.listed_of(tile) >= count(tile):
		return "No more in the cabinet"
	return ""


## Lists one copy, or returns why it can't.
func add_to_bag(bag: Bag, tile: Tile) -> String:
	var refusal := add_refusal(bag, tile)
	if refusal.is_empty():
		bag.list_one(tile)
		changed.emit()
	return refusal


func remove_from_bag(bag: Bag, tile: Tile) -> void:
	bag.unlist_one(tile)
	changed.emit()


func status(bag: Bag) -> BagStatus:
	var result := BagStatus.new()
	result.listed = bag.listed()
	for entry in bag.entries():
		var listed := bag.listed_of(entry)
		var held := count(entry)
		result.owned += mini(listed, held)
		if listed > held:
			result.missing[entry.key()] = listed - held
			result._missing_tiles[entry.key()] = entry
	if result.owned < rules.min_size:
		result.state = BagStatus.State.INVALID
	elif result.owned < result.listed:
		result.state = BagStatus.State.SHORT
	return result


## Every marked bag, valid or not: an invalid one keeps its mark and its slot (#232).
func travelling_count() -> int:
	var total_marked := 0
	for bag in bags:
		if bag.travelling:
			total_marked += 1
	return total_marked


func travel_refusal(bag: Bag) -> String:
	var bag_status := status(bag)
	if bag_status.state == BagStatus.State.INVALID:
		return "Needs %d more tiles to travel" % (rules.min_size - bag_status.owned)
	if not bag.travelling and travelling_count() >= rules.shortlist:
		return "Only %d bags can travel" % rules.shortlist
	return ""


func mark_travel(bag: Bag) -> String:
	var refusal := travel_refusal(bag)
	if refusal.is_empty():
		bag.travelling = true
		changed.emit()
	return refusal


func unmark_travel(bag: Bag) -> void:
	bag.travelling = false
	changed.emit()


## What a parade receives: travelling bags that aren't invalid, one entry per owned copy.
func snapshot() -> Array[BagSnapshot]:
	var result: Array[BagSnapshot] = []
	for bag in bags:
		if not bag.travelling or status(bag).state == BagStatus.State.INVALID:
			continue
		var bag_snapshot := BagSnapshot.new()
		bag_snapshot.bag_name = bag.bag_name
		for entry in bag.entries():
			for copy in mini(bag.listed_of(entry), count(entry)):
				bag_snapshot.tiles.append(entry)
		result.append(bag_snapshot)
	return result
