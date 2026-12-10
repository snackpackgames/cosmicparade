extends GutTest

const REALM_SCENE := preload("res://realm/realm.tscn")

var _roster: TileRoster
var _stock: MaterialStock
var _cabinet: Cabinet
var _kiln: Kiln
var _workbench: Workbench
var _spirit_roster: SpiritRoster
var _spirit_stock: SpiritStock
var _circle: SpiritCircle


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_stock = MaterialStock.starting(_roster)
	_cabinet = Cabinet.new(load(BagRules.DEFAULT_PATH))
	_kiln = Kiln.new(_roster, _stock, _cabinet)
	_workbench = load("res://ui/workbench/workbench.tscn").instantiate()
	add_child_autofree(_workbench)
	_spirit_roster = load(SpiritRoster.PLACEHOLDER_PATH)
	var rules: SpiritRules = load(SpiritRules.DEFAULT_PATH)
	_spirit_stock = SpiritStock.starting(_spirit_roster, rules)
	_circle = SpiritCircle.new(_spirit_roster, rules, _spirit_stock)


func _tile(glaze_index: int = 0) -> Tile:
	return Tile.create(_roster.clays[0], _roster.glazes[glaze_index], Atmosphere.Kind.OXIDATION)


func _lustre(lustre_name: String) -> Lustre:
	for candidate in _spirit_roster.lustre_lists[0].lustres:
		if candidate.lustre_name == lustre_name:
			return candidate
	return null


func _warden() -> SpiritRecord:
	return _circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))


# Summoned as the Altar leaves it, without the board that would draw it there.
func _summoned(record: SpiritRecord) -> SpiritRecord:
	record.state = SpiritRecord.State.SUMMONED
	record.summon_left = 3
	return record


func _bench(summon_warden: bool = true) -> LustreBench:
	if summon_warden:
		_summoned(_warden())
	_workbench.open(_kiln, AltarReading.of([] as Array[Vector2i], []), &"lustre", _circle)
	return _workbench.lustre_bench()


func test_only_unlustred_stacks_are_listed() -> void:
	_cabinet.add(_tile(0), 2)
	_cabinet.add(_tile(1).with_lustre(_lustre("Sap glow")))
	var listed := _bench().listed_tiles()
	assert_eq(listed.size(), 1)
	assert_eq(listed[0].key(), _tile(0).key())


func test_stacks_read_their_name_and_count() -> void:
	_cabinet.add(_tile(0), 2)
	var bench := _bench()
	assert_eq(bench.stack_button(_tile(0)).text, "%s ×2" % _tile(0).display_name())


func test_higher_tier_lustres_show_disabled_at_bond_one() -> void:
	_cabinet.add(_tile(0))
	var bench := _bench()
	var grove := bench.lustre_button(_lustre("Warden's grove"))
	assert_eq(grove.text, "Warden's grove (tier 3)")
	assert_true(grove.disabled)
	assert_eq(grove.tooltip_text, "Needs bond tier III")
	assert_false(bench.lustre_button(_lustre("Sap glow")).disabled)


func test_raising_bond_enables_them() -> void:
	_cabinet.add(_tile(0))
	var bench := _bench()
	_circle.add_bond(_warden(), 300)
	bench.refresh()
	assert_false(bench.lustre_button(_lustre("Warden's grove")).disabled)


func test_lustring_moves_one_copy_to_the_lustred_stack() -> void:
	_cabinet.add(_tile(0), 2)
	var bench := _bench()
	bench.select(_tile(0), _lustre("Sap glow"))
	var lustred := bench.lustre()
	assert_not_null(lustred)
	assert_eq(_cabinet.count(_tile(0)), 1)
	assert_eq(_cabinet.count(lustred), 1)
	assert_eq(bench.stack_button(_tile(0)).text, "%s ×1" % _tile(0).display_name())


func test_lustring_the_last_copy_refreshes_the_list() -> void:
	_cabinet.add(_tile(0))
	_cabinet.add(_tile(1))
	var bench := _bench()
	bench.select(_tile(0), _lustre("Sap glow"))
	bench.lustre()
	for listed in bench.listed_tiles():
		assert_ne(listed.key(), _tile(0).key())
	assert_null(bench.selected_tile(), "no stale selection")
	assert_true(bench.lustre_action().disabled)


func test_lustring_costs_nothing() -> void:
	_cabinet.add(_tile(0))
	var bench := _bench()
	bench.select(_tile(0), _lustre("Sap glow"))
	bench.lustre()
	for clay in _roster.clays:
		assert_eq(_stock.count(clay), _roster.starting_clay)
	for glaze in _roster.glazes:
		assert_eq(_stock.count(glaze), _roster.starting_glaze)
	for fuel in _roster.fuels:
		assert_eq(_stock.count(fuel), _roster.starting_fuel)


func test_the_preview_shows_the_lustred_front() -> void:
	_cabinet.add(_tile(0))
	var bench := _bench()
	bench.select(_tile(0), _lustre("Sap glow"))
	assert_eq(bench.preview().lines()[3], "✦ Sap glow: Root this tile.")


func test_choosing_lustre_on_the_ring_opens_the_lustre_tab() -> void:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	realm.cursor.aim_at(Vector2i.ZERO)
	realm.open_ring_under_cursor()
	realm.action_ring.chosen.emit(&"lustre")
	assert_true(realm.workbench.is_open())
	assert_eq(realm.workbench.current_tab(), &"lustre")


# The bond key raises the selected spirit's bond now, not M3's stand-in on the kiln.
# https://github.com/snackpackgames/cosmicparade/issues/277
func test_debug_bond_needs_a_selected_spirit() -> void:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	var before: Array[int] = []
	for record in realm.circle.records:
		before.append(record.bond)
	var event := InputEventAction.new()
	event.action = &"debug_raise_bond"
	event.pressed = true
	realm._unhandled_input(event)
	var after: Array[int] = []
	for record in realm.circle.records:
		after.append(record.bond)
	assert_eq(after, before)


# Only a summoned spirit lustres, up to its tier per parade.
# https://github.com/snackpackgames/cosmicparade/issues/278
func test_the_lustre_tab_lists_summoned_spirits_first() -> void:
	_cabinet.add(_tile(0))
	var bench := _bench()
	var first_column := bench.get_child(0)
	assert_eq((first_column.get_child(0) as Label).text, "Summoned spirits")
	var button := bench.spirit_button(_warden())
	assert_eq(button.get_parent().get_parent(), first_column)
	assert_eq(button.text, "Moss Warden · 1 left")
	assert_false(button.disabled)


func test_a_tier_two_lustre_needs_bond_tier_two() -> void:
	_cabinet.add(_tile(0))
	var bench := _bench()
	var roots := bench.lustre_button(_lustre("Deep roots"))
	assert_true(roots.disabled)
	assert_eq(roots.tooltip_text, "Needs bond tier II")
	_circle.add_bond(_warden(), 100)
	bench.refresh()
	assert_false(bench.lustre_button(_lustre("Deep roots")).disabled)


func test_a_spent_spirit_cannot_lustre() -> void:
	_cabinet.add(_tile(0), 3)
	var bench := _bench()
	bench.select(_tile(0), _lustre("Sap glow"))
	assert_not_null(bench.lustre())
	var button := bench.spirit_button(_warden())
	assert_eq(button.text, "Moss Warden · 0 left")
	assert_true(button.disabled)
	assert_eq(button.tooltip_text, "No lustres left this parade")
	assert_true(bench.lustre_action().disabled)
	assert_null(_circle.lustre(_warden(), _kiln, _tile(0), _lustre("Sap glow")))
	assert_eq(_cabinet.count(_tile(0)), 2)


func test_a_new_parade_restores_the_lustres() -> void:
	_cabinet.add(_tile(0), 3)
	var bench := _bench()
	bench.select(_tile(0), _lustre("Sap glow"))
	bench.lustre()
	_circle.begin_parade()
	bench.refresh()
	assert_false(bench.spirit_button(_warden()).disabled)
	assert_false(bench.lustre_action().disabled)


func test_with_none_summoned_the_tab_says_so() -> void:
	_cabinet.add(_tile(0))
	var bench := _bench(false)
	assert_has(bench.notices(), "No summoned spirit. Summon one at the Altar.")
	assert_null(bench.spirit_button(_warden()))
	assert_null(bench.lustre_button(_lustre("Sap glow")))
	bench.select(_tile(0), _lustre("Sap glow"))
	assert_null(bench.lustre())
