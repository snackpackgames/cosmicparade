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


func _named(items: Array, property: String, wanted: String) -> Resource:
	for item: Resource in items:
		if item.get(property) == wanted:
			return item
	return null


func _reading(domains: Array[Domain.Kind]) -> AltarReading:
	var hex := Vector2i.ZERO
	var zones: Array[InfluenceZone] = []
	for domain in domains:
		zones.append(InfluenceZone.project(domain, [hex] as Array[Vector2i], 1))
	return AltarReading.of([hex] as Array[Vector2i], zones)


func _moss() -> Clay:
	return _named(_roster.clays, "clay_name", "Moss loam")


func test_a_locked_clay_shows_disabled_with_its_reason() -> void:
	_workbench.open(_kiln, _reading([]), &"fire")
	var button := _workbench.fire_slots().button_for(_moss())
	assert_true(button.disabled)
	assert_eq(button.tooltip_text, "Needs a Forest shrine reaching the Altar")


func test_buttons_show_their_stock() -> void:
	_workbench.open(_kiln, _reading([Domain.Kind.FOREST]), &"fire")
	assert_eq(_workbench.fire_slots().button_for(_moss()).text, "Moss loam ×8")


func test_firing_consumes_stock_and_fills_the_cabinet() -> void:
	_workbench.open(_kiln, _reading([Domain.Kind.FOREST]), &"fire")
	var slots := _workbench.fire_slots()
	var glaze: Glaze = _roster.glazes[0]
	var fuel: Fuel = _roster.fuels[0]
	slots.select(_moss(), glaze, fuel)
	watch_signals(_workbench)
	var tiles := slots.fire()
	assert_eq(tiles.size(), 1)
	assert_eq(_stock.count(_moss()), 7)
	assert_eq(_stock.count(glaze), 7)
	assert_eq(_stock.count(fuel), 11)
	assert_eq(_cabinet.total(), 1)
	assert_signal_emitted(_workbench, "fired")
	assert_eq(slots.button_for(_moss()).text, "Moss loam ×7")


func test_fire_is_disabled_with_the_kilns_refusal() -> void:
	_workbench.open(_kiln, _reading([]), &"fire")
	var slots := _workbench.fire_slots()
	slots.select(_moss(), _roster.glazes[0], _roster.fuels[0])
	assert_true(slots.fire_button().disabled)
	assert_eq(slots.fire_button().tooltip_text, "Needs a Forest shrine reaching the Altar")
	assert_eq(slots.fire(), [] as Array[Tile])


func test_reopening_reads_the_shrines_afresh() -> void:
	_workbench.open(_kiln, _reading([]), &"fire")
	assert_true(_workbench.fire_slots().button_for(_moss()).disabled)
	_workbench.close()
	_workbench.open(_kiln, _reading([Domain.Kind.FOREST]), &"fire")
	assert_false(_workbench.fire_slots().button_for(_moss()).disabled)


func test_cancel_closes_the_workbench() -> void:
	_workbench.open(_kiln, _reading([]), &"fire")
	watch_signals(_workbench)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	_workbench._input(event)
	assert_false(_workbench.is_open())
	assert_signal_emitted(_workbench, "closed")


func test_choosing_fire_on_the_ring_opens_the_workbench_on_fire() -> void:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	realm.cursor.aim_at(Vector2i.ZERO)
	realm.open_ring_under_cursor()
	realm.action_ring.chosen.emit(&"fire")
	assert_true(realm.workbench.is_open())
	assert_eq(realm.workbench.current_tab(), &"fire")
	var before := realm.cursor.targeted_hex
	var event := InputEventAction.new()
	event.action = &"realm_target_right"
	event.pressed = true
	realm._unhandled_input(event)
	assert_eq(realm.cursor.targeted_hex, before, "the realm ignores input under the workbench")
