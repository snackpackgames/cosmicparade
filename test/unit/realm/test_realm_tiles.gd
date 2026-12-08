extends GutTest
## The realm owns the tile state: the roster's stock, the cabinet and the kiln, and the cabinet
## indicator that follows the cabinet.

const REALM_SCENE := preload("res://realm/realm.tscn")


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func _tile(realm: Realm) -> Tile:
	return Tile.create(
		realm.TILE_ROSTER.clays[0], realm.TILE_ROSTER.glazes[0], Atmosphere.Kind.OXIDATION
	)


func test_a_new_realm_starts_with_the_starting_stock_and_an_empty_cabinet() -> void:
	var realm := await _realm()
	for clay in realm.TILE_ROSTER.clays:
		assert_eq(realm.stock.count(clay), realm.TILE_ROSTER.starting_clay)
	for fuel in realm.TILE_ROSTER.fuels:
		assert_eq(realm.stock.count(fuel), realm.TILE_ROSTER.starting_fuel)
	assert_eq(realm.cabinet.total(), 0)
	assert_eq(realm.kiln.stock, realm.stock)
	assert_eq(realm.kiln.cabinet, realm.cabinet)


func test_the_indicator_follows_the_cabinet() -> void:
	var realm := await _realm()
	assert_eq(realm.cabinet_indicator.text(), "Cabinet · 0")
	realm.cabinet.add(_tile(realm))
	assert_eq(realm.cabinet_indicator.text(), "Cabinet · 1")


func test_refill_restores_stock() -> void:
	var realm := await _realm()
	var glaze: Glaze = realm.TILE_ROSTER.glazes[0]
	realm.stock.take(glaze)
	realm.stock.take(glaze)
	realm.refill_stock()
	assert_eq(realm.stock.count(glaze), realm.TILE_ROSTER.starting_glaze)


func test_the_refill_key_refills_in_a_debug_build() -> void:
	var realm := await _realm()
	var glaze: Glaze = realm.TILE_ROSTER.glazes[0]
	realm.stock.take(glaze)
	var event := InputEventAction.new()
	event.action = &"debug_refill_stock"
	event.pressed = true
	realm._unhandled_input(event)
	assert_eq(realm.stock.count(glaze), realm.TILE_ROSTER.starting_glaze)
