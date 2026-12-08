extends GutTest

var _roster: TileRoster
var _stock: MaterialStock
var _cabinet: Cabinet
var _kiln: Kiln
var _moss: Clay
var _cinder: Clay
var _copper: Glaze
var _pine: Fuel
var _sawdust: Fuel


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_stock = MaterialStock.starting(_roster)
	_cabinet = Cabinet.new(load(BagRules.DEFAULT_PATH))
	_kiln = Kiln.new(_roster, _stock, _cabinet)
	_moss = _clay("Moss loam")
	_cinder = _clay("Cinder clay")
	_copper = _roster.glazes[0]
	_pine = _fuel("Dry pine")
	_sawdust = _fuel("Damp sawdust")


func _clay(clay_name: String) -> Clay:
	for clay in _roster.clays:
		if clay.clay_name == clay_name:
			return clay
	return null


func _fuel(fuel_name: String) -> Fuel:
	for fuel in _roster.fuels:
		if fuel.fuel_name == fuel_name:
			return fuel
	return null


func _reading(domains: Array[Domain.Kind]) -> AltarReading:
	var hex := Vector2i.ZERO
	var zones: Array[InfluenceZone] = []
	for domain in domains:
		zones.append(InfluenceZone.project(domain, [hex] as Array[Vector2i], 1))
	return AltarReading.of([hex] as Array[Vector2i], zones)


func _forest() -> AltarReading:
	return _reading([Domain.Kind.FOREST] as Array[Domain.Kind])


func _both() -> AltarReading:
	return _reading([Domain.Kind.FOREST, Domain.Kind.FLAME] as Array[Domain.Kind])


func _sap() -> Lustre:
	for candidate in _roster.lustre_list.lustres:
		if candidate.tier == 1:
			return candidate
	return null


func _ashwood() -> Clay:
	return _clay("Ashwood clay")


func test_a_forest_clay_is_locked_without_a_forest_shrine() -> void:
	assert_eq(
		_kiln.clay_refusal(_moss, AltarReading.new()), "Needs a Forest shrine reaching the Altar"
	)


func test_a_two_domain_clay_needs_both_shrines() -> void:
	assert_eq(
		_kiln.clay_refusal(_ashwood(), _forest()), "Needs a Flame shrine reaching the Altar"
	)
	assert_eq(
		_kiln.clay_refusal(_ashwood(), AltarReading.new()),
		"Needs a Forest and a Flame shrine reaching the Altar"
	)
	assert_eq(_kiln.clay_refusal(_ashwood(), _both()), "")


func test_firing_consumes_one_of_each_and_adds_the_tile() -> void:
	var tile := _kiln.fire(_moss, _copper, _pine, _forest())
	assert_not_null(tile)
	assert_eq(_stock.count(_moss), 7)
	assert_eq(_stock.count(_copper), 7)
	assert_eq(_stock.count(_pine), 11)
	assert_eq(_cabinet.count(tile), 1)


func test_the_same_inputs_always_make_the_same_tile() -> void:
	var first := _kiln.fire(_moss, _copper, _pine, _forest())
	var second := _kiln.fire(_moss, _copper, _pine, _forest())
	assert_eq(first.key(), second.key())
	assert_eq(_cabinet.count(first), 2)


func test_the_fuel_sets_the_variant() -> void:
	assert_eq(_kiln.preview(_moss, _copper, _pine).variant().look_name, "Turquoise")
	assert_eq(_kiln.preview(_moss, _copper, _sawdust).variant().look_name, "Oxblood")


func test_preview_uses_nothing() -> void:
	_kiln.preview(_moss, _copper, _pine)
	assert_eq(_stock.count(_moss), 8)
	assert_eq(_cabinet.total(), 0)


func test_fire_many_stops_when_stock_runs_out() -> void:
	_stock.add(_moss, -6)
	assert_eq(_kiln.fire_many(_moss, _copper, _pine, _forest(), 5).size(), 2)
	assert_eq(_kiln.most_firable(_moss, _copper, _pine, _forest()), 0)


func test_a_locked_clay_fires_nothing() -> void:
	assert_null(_kiln.fire(_moss, _copper, _pine, AltarReading.new()))
	assert_eq(_stock.count(_moss), 8)
	assert_eq(_cabinet.total(), 0)
	assert_eq(_kiln.most_firable(_moss, _copper, _pine, AltarReading.new()), 0)


func test_missing_stock_is_named() -> void:
	_stock.add(_copper, -8)
	assert_eq(_kiln.fire_refusal(_moss, _copper, _pine, _forest()), "No Copper in stock")


func test_most_firable_is_the_smallest_stock() -> void:
	_stock.add(_copper, -3)
	assert_eq(_kiln.most_firable(_moss, _copper, _pine, _forest()), 5)


func test_fuel_for_prefers_a_fuel_with_stock() -> void:
	assert_eq(_kiln.fuel_for(Atmosphere.Kind.OXIDATION), _pine)
	assert_eq(_kiln.fuel_for(Atmosphere.Kind.REDUCTION), _sawdust)


func test_lustring_moves_one_copy_between_stacks() -> void:
	_kiln.fire_many(_moss, _copper, _pine, _forest(), 3)
	var plain := _kiln.preview(_moss, _copper, _pine)
	var lustred := _kiln.lustre(plain, _sap())
	assert_not_null(lustred)
	assert_eq(_cabinet.count(plain), 2)
	assert_eq(_cabinet.count(lustred), 1)
	var keys: Array[String] = []
	for stack in _cabinet.stacks():
		keys.append(stack.key())
	assert_has(keys, lustred.key())
	assert_eq(_stock.count(_copper), 5)


func test_a_tier_two_lustre_is_refused_at_bond_one_and_allowed_after_a_raise() -> void:
	var tier_two: Lustre = null
	for candidate in _roster.lustre_list.lustres:
		if candidate.tier == 2:
			tier_two = candidate
	assert_not_null(tier_two)
	_kiln.fire(_moss, _copper, _pine, _forest())
	var plain := _kiln.preview(_moss, _copper, _pine)
	assert_eq(_kiln.lustre_refusal(tier_two), "Needs bond tier II")
	assert_null(_kiln.lustre(plain, tier_two))
	_kiln.raise_bond()
	assert_not_null(_kiln.lustre(plain, tier_two))


func test_a_lustred_tile_cannot_be_lustred_again() -> void:
	_kiln.fire(_moss, _copper, _pine, _forest())
	var lustred := _kiln.lustre(_kiln.preview(_moss, _copper, _pine), _sap())
	assert_null(_kiln.lustre(lustred, _sap()))


func test_lustring_a_tile_the_cabinet_lacks_does_nothing() -> void:
	var plain := _kiln.preview(_moss, _copper, _pine)
	assert_null(_kiln.lustre(plain, _sap()))
	assert_eq(_cabinet.total(), 0)


func test_raising_the_bond_stops_at_the_highest_tier() -> void:
	for i in 10:
		_kiln.raise_bond()
	assert_eq(_kiln.bond_tier, _roster.lustre_list.highest_tier())
