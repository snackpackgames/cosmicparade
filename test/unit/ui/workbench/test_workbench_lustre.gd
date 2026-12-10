extends GutTest

const REALM_SCENE := preload("res://realm/realm.tscn")

var _roster: TileRoster
var _stock: MaterialStock
var _cabinet: Cabinet
var _kiln: Kiln
var _workbench: Workbench


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_stock = MaterialStock.starting(_roster)
	_cabinet = Cabinet.new(load(BagRules.DEFAULT_PATH))
	_kiln = Kiln.new(_roster, _stock, _cabinet)
	_workbench = load("res://ui/workbench/workbench.tscn").instantiate()
	add_child_autofree(_workbench)


func _tile(glaze_index: int = 0) -> Tile:
	return Tile.create(_roster.clays[0], _roster.glazes[glaze_index], Atmosphere.Kind.OXIDATION)


func _lustre(lustre_name: String) -> Lustre:
	for candidate in _roster.lustre_list.lustres:
		if candidate.lustre_name == lustre_name:
			return candidate
	return null


func _bench() -> LustreBench:
	_workbench.open(_kiln, AltarReading.of([] as Array[Vector2i], []), &"lustre")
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
	_kiln.raise_bond()
	_kiln.raise_bond()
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
