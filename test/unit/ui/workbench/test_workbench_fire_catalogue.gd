extends GutTest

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


func _forest() -> AltarReading:
	var hex := Vector2i.ZERO
	var zones: Array[InfluenceZone] = [InfluenceZone.project(
		Domain.Kind.FOREST, [hex] as Array[Vector2i], 1
	)]
	return AltarReading.of([hex] as Array[Vector2i], zones)


func _moss() -> Clay:
	for clay in _roster.clays:
		if clay.clay_name == "Moss loam":
			return clay
	return null


func _catalogue() -> FireCatalogue:
	_workbench.open(_kiln, _forest(), &"fire")
	_workbench.show_fire_view(&"catalogue")
	return _workbench.fire_catalogue()


func test_the_catalogue_shows_every_clay_glaze_and_atmosphere() -> void:
	assert_eq(_catalogue().card_count(), 18)


func test_fire_many_is_capped_by_the_scarcest_material() -> void:
	var catalogue := _catalogue()
	var glaze: Glaze = _roster.glazes[0]
	for i in _roster.starting_glaze - 2:
		_stock.take(glaze)
	catalogue.select(_moss(), glaze, Atmosphere.Kind.OXIDATION)
	assert_eq(catalogue.max_times(), 2)
	assert_eq(catalogue.count_control().max_value, 2.0)
	assert_eq(catalogue.fire(5).size(), 2, "never past the cap")
	assert_eq(_cabinet.total(), 2)
	assert_eq(_stock.count(glaze), 0)


func test_firing_from_the_catalogue_emits_fired_once() -> void:
	var catalogue := _catalogue()
	catalogue.select(_moss(), _roster.glazes[0], Atmosphere.Kind.OXIDATION)
	watch_signals(_workbench)
	catalogue.fire(3)
	assert_signal_emit_count(_workbench, "fired", 1)


func test_a_locked_card_shows_disabled_with_its_reason() -> void:
	_workbench.open(_kiln, AltarReading.of([] as Array[Vector2i], []), &"fire")
	_workbench.show_fire_view(&"catalogue")
	var card := _workbench.fire_catalogue().card_for(
		_moss(), _roster.glazes[0], Atmosphere.Kind.OXIDATION
	)
	assert_true(card.disabled)
	assert_eq(card.tooltip_text, "Needs a Forest shrine reaching the Altar")


func test_the_workbench_reopens_on_the_view_used_last() -> void:
	_workbench.open(_kiln, _forest(), &"fire")
	assert_eq(_workbench.fire_view, &"slots")
	assert_not_null(_workbench.fire_slots())
	_workbench.show_fire_view(&"catalogue")
	_workbench.close()
	_workbench.open(_kiln, _forest(), &"fire")
	assert_eq(_workbench.fire_view, &"catalogue")
	assert_not_null(_workbench.fire_catalogue())
	assert_null(_workbench.fire_slots())
