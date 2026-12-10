extends GutTest
## The cabinet as shelves: a cell per clay, glaze and atmosphere, and filters that fade.

var _roster: TileRoster
var _cabinet: Cabinet
var _shelves: CabinetShelves


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_cabinet = Cabinet.new(load(BagRules.DEFAULT_PATH))
	_shelves = CabinetShelves.new()
	add_child_autofree(_shelves)


func after_each() -> void:
	await wait_process_frames(1)


func _clay(clay_name: String) -> Clay:
	for clay in _roster.clays:
		if clay.clay_name == clay_name:
			return clay
	return null


func _tile(clay_name: String, lustre: Lustre = null) -> Tile:
	return Tile.create(_clay(clay_name), _roster.glazes[0], Atmosphere.Kind.OXIDATION, lustre)


func _sap() -> Lustre:
	return (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0].lustres[0]


func test_the_shelves_have_a_cell_per_clay_glaze_and_atmosphere() -> void:
	_shelves.configure(_cabinet, _roster)
	assert_eq(_shelves.cell_count(), 18)


func test_a_stack_shows_its_count() -> void:
	var moss := _tile("Moss loam")
	_cabinet.add(moss, 3)
	_shelves.configure(_cabinet, _roster)
	var texts: Array[String] = []
	for label in _shelves.stack_control(moss).find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	assert_eq(texts, [" ×3"] as Array[String])


func test_a_lustred_stack_sits_in_its_base_cell() -> void:
	var plain := _tile("Moss loam")
	var lustred := plain.with_lustre(_sap())
	_cabinet.add(lustred)
	_cabinet.add(plain)
	_shelves.configure(_cabinet, _roster)
	var plain_control := _shelves.stack_control(plain)
	var lustred_control := _shelves.stack_control(lustred)
	assert_eq(plain_control.get_parent(), lustred_control.get_parent(), "one cell")
	assert_lt(plain_control.get_index(), lustred_control.get_index(), "unlustred first")


func test_a_filter_fades_and_never_hides() -> void:
	var moss := _tile("Moss loam")
	var cinder := _tile("Cinder clay")
	_cabinet.add(moss)
	_cabinet.add(cinder)
	_shelves.configure(_cabinet, _roster)
	_shelves.filter = &"flame"
	assert_true(_shelves.stack_control(moss).visible)
	assert_almost_eq(_shelves.stack_control(moss).modulate.a, 0.2, 0.001)
	assert_almost_eq(_shelves.stack_control(cinder).modulate.a, 1.0, 0.001)
	_shelves.filter = &"lustred"
	assert_almost_eq(_shelves.stack_control(cinder).modulate.a, 0.2, 0.001)


func test_the_filters_come_from_the_roster() -> void:
	assert_eq(
		CabinetShelves.filters_for(_roster),
		[&"all", &"forest", &"flame", &"lustred"] as Array[StringName]
	)
