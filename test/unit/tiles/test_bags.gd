extends GutTest

var _roster: TileRoster
var _cabinet: Cabinet


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_cabinet = Cabinet.new(load(BagRules.DEFAULT_PATH))


func _tile(clay_index := 0, glaze_index := 0, lustre: Lustre = null) -> Tile:
	return Tile.create(
		_roster.clays[clay_index], _roster.glazes[glaze_index], Atmosphere.Kind.OXIDATION, lustre
	)


# `distinct` different base tiles, `copies` of each, owned and listed in the bag.
func _filled(bag: Bag, distinct: int, copies: int) -> void:
	var made := 0
	for clay_index in _roster.clays.size():
		for glaze_index in _roster.glazes.size():
			if made >= distinct:
				return
			var tile := _tile(clay_index, glaze_index)
			_cabinet.add(tile, copies)
			for i in copies:
				_cabinet.add_to_bag(bag, tile)
			made += 1


func test_a_new_bag_takes_the_lowest_unused_number() -> void:
	var first := _cabinet.new_bag()
	var second := _cabinet.new_bag()
	assert_eq(second.bag_name, "Bag 2")
	_cabinet.delete_bag(first)
	assert_eq(_cabinet.new_bag().bag_name, "Bag 1")


func test_renaming_to_blank_keeps_the_name() -> void:
	var bag := _cabinet.new_bag()
	_cabinet.rename_bag(bag, "   ")
	assert_eq(bag.bag_name, "Bag 1")
	_cabinet.rename_bag(bag, " Forest ")
	assert_eq(bag.bag_name, "Forest")


func test_the_copy_cap_counts_lustred_and_plain_copies_together() -> void:
	var bag := _cabinet.new_bag()
	var sap: Lustre = (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0].lustres[0]
	var plain := _tile()
	var lustred := _tile(0, 0, sap)
	_cabinet.add(plain, 3)
	_cabinet.add(lustred, 2)
	_cabinet.add_to_bag(bag, lustred)
	_cabinet.add_to_bag(bag, lustred)
	assert_eq(_cabinet.add_to_bag(bag, plain), "")
	assert_eq(_cabinet.add_to_bag(bag, plain), "Copy cap reached")


func test_a_full_bag_refuses() -> void:
	var bag := _cabinet.new_bag()
	_filled(bag, 7, 3)
	assert_eq(bag.listed(), 20)
	var extra := _tile(2, 2)
	_cabinet.add(extra, 3)
	assert_eq(_cabinet.add_refusal(bag, extra), "This bag is full")


func test_a_bag_cannot_list_more_than_the_cabinet_holds() -> void:
	var bag := _cabinet.new_bag()
	_cabinet.add(_tile(), 2)
	_cabinet.add_to_bag(bag, _tile())
	_cabinet.add_to_bag(bag, _tile())
	assert_eq(_cabinet.add_to_bag(bag, _tile()), "No more in the cabinet")


func test_two_bags_may_list_the_same_copies() -> void:
	var first := _cabinet.new_bag()
	var second := _cabinet.new_bag()
	_cabinet.add(_tile(), 3)
	for i in 3:
		_cabinet.add_to_bag(first, _tile())
		_cabinet.add_to_bag(second, _tile())
	assert_eq(_cabinet.status(first).owned, 3)
	assert_eq(_cabinet.status(second).owned, 3)


func test_status_ready_short_and_invalid() -> void:
	var bag := _cabinet.new_bag()
	_filled(bag, 4, 3)
	assert_eq(_cabinet.status(bag).state, BagStatus.State.READY)
	var extra := _tile(2, 2)
	_cabinet.add(extra)
	_cabinet.add_to_bag(bag, extra)
	_cabinet.take(extra)
	var short := _cabinet.status(bag)
	assert_eq(short.state, BagStatus.State.SHORT)
	assert_eq(short.missing, {extra.key(): 1})
	assert_eq(short.missing_tiles()[0].key(), extra.key())
	var small := _cabinet.new_bag()
	_cabinet.add_to_bag(small, _tile())
	assert_eq(_cabinet.status(small).state, BagStatus.State.INVALID)


func test_removing_the_last_listed_copy_drops_the_entry() -> void:
	var bag := _cabinet.new_bag()
	_cabinet.add(_tile())
	_cabinet.add_to_bag(bag, _tile())
	_cabinet.remove_from_bag(bag, _tile())
	assert_eq(bag.entries().size(), 0)


func test_deleting_a_bag_leaves_the_cabinet_untouched() -> void:
	var bag := _cabinet.new_bag()
	_filled(bag, 4, 3)
	_cabinet.delete_bag(bag)
	assert_eq(_cabinet.total(), 12)
	assert_eq(_cabinet.bags.size(), 0)
