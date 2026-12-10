extends GutTest

var _roster: TileRoster
var _cabinet: Cabinet
var _kiln: Kiln


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_cabinet = Cabinet.new(load(BagRules.DEFAULT_PATH))
	_kiln = Kiln.new(_roster, MaterialStock.starting(_roster), _cabinet)


func _tile(clay_index: int, glaze_index: int) -> Tile:
	return Tile.create(
		_roster.clays[clay_index], _roster.glazes[glaze_index], Atmosphere.Kind.OXIDATION
	)


func _base_tiles() -> Array[Tile]:
	var result: Array[Tile] = []
	for clay_index in _roster.clays.size():
		for glaze_index in _roster.glazes.size():
			result.append(_tile(clay_index, glaze_index))
	return result


# A bag listing `listed` tiles, three copies of each base tile; the cabinet owns `owned` of them.
func _bag(listed: int, owned: int = -1) -> Bag:
	var bag := _cabinet.new_bag()
	var bases := _base_tiles()
	var remaining := listed
	var index := 0
	while remaining > 0:
		var copies := mini(3, remaining)
		_cabinet.add(bases[index], copies)
		for i in copies:
			_cabinet.add_to_bag(bag, bases[index])
		remaining -= copies
		index += 1
	var to_remove := (listed - owned) if owned >= 0 else 0
	var back := bases[index - 1]
	for i in to_remove:
		_cabinet.take(back)
	return bag


func test_an_invalid_bag_cannot_be_marked() -> void:
	var bag := _bag(5)
	assert_eq(_cabinet.mark_travel(bag), "Needs 7 more tiles to travel")
	assert_false(bag.travelling)


func test_the_shortlist_caps_marked_bags() -> void:
	for i in 3:
		assert_eq(_cabinet.mark_travel(_bag(12)), "")
	var fourth := _bag(12)
	assert_eq(_cabinet.mark_travel(fourth), "Only 3 bags can travel")
	assert_eq(_cabinet.travelling_count(), 3)


func test_unmarking_always_succeeds() -> void:
	var bag := _bag(12)
	_cabinet.mark_travel(bag)
	_cabinet.unmark_travel(bag)
	assert_false(bag.travelling)


func test_a_short_bag_snapshots_only_what_is_owned() -> void:
	var bag := _bag(13, 12)
	assert_eq(_cabinet.status(bag).state, BagStatus.State.SHORT)
	assert_eq(_cabinet.mark_travel(bag), "")
	var snapshots := _cabinet.snapshot()
	assert_eq(snapshots.size(), 1)
	assert_eq(snapshots[0].bag_name, bag.bag_name)
	assert_eq(snapshots[0].tiles.size(), 12)


func test_an_unmarked_bag_is_not_snapshotted() -> void:
	_bag(12)
	assert_eq(_cabinet.snapshot().size(), 0)


func test_lustring_a_listed_copy_leaves_the_bag_listing_it() -> void:
	var bag := _bag(13)
	var plain := _base_tiles()[4]
	assert_eq(_cabinet.status(bag).state, BagStatus.State.READY)
	_kiln.lustre(plain, _warden_lustres().unlocked(1)[0])
	assert_eq(bag.listed_of(plain), 1)
	assert_eq(_cabinet.status(bag).state, BagStatus.State.SHORT)


func test_an_invalid_travelling_bag_keeps_its_mark_and_is_not_snapshotted() -> void:
	var bag := _bag(12)
	_cabinet.mark_travel(bag)
	_kiln.lustre(_base_tiles()[0], _warden_lustres().unlocked(1)[0])
	assert_eq(_cabinet.status(bag).state, BagStatus.State.INVALID)
	assert_true(bag.travelling)
	assert_eq(_cabinet.travelling_count(), 1)
	assert_eq(_cabinet.snapshot().size(), 0)


func test_deleting_a_travelling_bag_frees_its_slot() -> void:
	var bag := _bag(12)
	_cabinet.mark_travel(bag)
	_cabinet.delete_bag(bag)
	assert_eq(_cabinet.travelling_count(), 0)


# The Moss Warden's lustre list, the first in the placeholder spirit roster.
func _warden_lustres() -> LustreList:
	return (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0]
