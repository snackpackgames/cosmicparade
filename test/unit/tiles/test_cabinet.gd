extends GutTest

var _roster: TileRoster
var _cabinet: Cabinet


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_cabinet = Cabinet.new(load(BagRules.DEFAULT_PATH))


func _tile(clay_index := 0, lustre: Lustre = null) -> Tile:
	return Tile.create(
		_roster.clays[clay_index], _roster.glazes[0], Atmosphere.Kind.OXIDATION, lustre
	)


func test_identical_tiles_stack() -> void:
	_cabinet.add(_tile())
	_cabinet.add(_tile())
	assert_eq(_cabinet.count(_tile()), 2)
	assert_eq(_cabinet.stacks().size(), 1)
	assert_eq(_cabinet.total(), 2)


func test_a_lustred_copy_is_its_own_stack() -> void:
	_cabinet.add(_tile())
	_cabinet.add(_tile(0, _warden_lustres().lustres[0]))
	assert_eq(_cabinet.stacks().size(), 2)


func test_taking_the_last_copy_drops_the_stack() -> void:
	_cabinet.add(_tile())
	assert_true(_cabinet.take(_tile()))
	assert_eq(_cabinet.stacks().size(), 0)
	assert_false(_cabinet.take(_tile()))


func test_stacks_are_sorted_by_key() -> void:
	_cabinet.add(_tile(2))
	_cabinet.add(_tile(0))
	var keys: Array[String] = []
	for stack in _cabinet.stacks():
		keys.append(stack.key())
	var sorted_keys := keys.duplicate()
	sorted_keys.sort()
	assert_eq(keys, sorted_keys)


func test_changed_is_emitted_on_add() -> void:
	watch_signals(_cabinet)
	_cabinet.add(_tile())
	assert_signal_emitted(_cabinet, "changed")


# The Moss Warden's lustre list, the first in the placeholder spirit roster.
func _warden_lustres() -> LustreList:
	return (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0]
