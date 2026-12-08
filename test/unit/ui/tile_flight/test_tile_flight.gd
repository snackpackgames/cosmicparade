extends GutTest


func _tile() -> Tile:
	var roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)
	return Tile.create(roster.clays[0], roster.glazes[0], Atmosphere.Kind.OXIDATION)


func test_a_flight_lands_and_frees_itself() -> void:
	var parent: Control = add_child_autofree(Control.new())
	var landed := [false]
	var flight := TileFlight.launch(
		parent, _tile(), Vector2(10, 10), Vector2(300, 40), func() -> void: landed[0] = true
	)
	assert_true(is_instance_valid(flight))
	assert_false(landed[0])
	await wait_seconds(0.7)
	assert_true(landed[0])
	assert_false(is_instance_valid(flight))


func test_a_flight_starts_centred_on_its_origin() -> void:
	var parent: Control = add_child_autofree(Control.new())
	var flight := TileFlight.launch(parent, _tile(), Vector2(100, 100), Vector2(300, 40), Callable())
	assert_eq(flight.position, Vector2(100, 100) - Vector2.ONE * TileFlight.EDGE / 2.0)
