extends GutTest
## The terrain debug probe, against the grove fixture on the realm's board.

const REALM_SCENE := preload("res://realm/realm.tscn")


func _stool(hex: Vector2i) -> InfluenceZone:
	return InfluenceZone.project(Domain.Kind.FOREST, [hex] as Array[Vector2i], 1)


func _stone(hex: Vector2i) -> InfluenceZone:
	return InfluenceZone.project(Domain.Kind.STONE, [hex] as Array[Vector2i], 2)


func _grove_zones() -> Array[InfluenceZone]:
	return (
		[
			_stone(Vector2i(3, 0)),
			_stool(Vector2i(-1, 0)),
			_stool(Vector2i(-2, 1)),
			_stool(Vector2i(-1, 1))
		]
		as Array[InfluenceZone]
	)


func _readout_for(hex: Vector2i) -> TerrainReadout:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_process_frames(1)
	realm.board.zones = _grove_zones()
	realm.board.rebuild(realm.board.hexes())
	var readout := realm.get_node("TerrainReadout") as TerrainReadout
	readout.refresh(hex)
	return readout


func test_a_contested_seam_names_the_winner_and_the_loser() -> void:
	var readout := await _readout_for(Vector2i(0, 0))
	var text := readout.text()
	assert_string_contains(text, "biome ground: no")
	assert_string_contains(text, "region interior: 3")
	assert_string_contains(text, "grove_placeholder  WON")
	assert_string_contains(text, "fall_placeholder  qualifies (lost on order)")


func test_a_failing_feature_names_its_first_failed_condition() -> void:
	var readout := await _readout_for(Vector2i(0, 0))
	assert_string_contains(readout.text(), "rim_placeholder  fails: inside Stone >= 1")


func test_an_uncovered_hex_says_so() -> void:
	var readout := await _readout_for(Vector2i(3, 3))
	assert_string_contains(readout.text(), "nothing covers this hex")
	assert_string_contains(readout.text(), "region interior: -")


func test_the_probe_is_a_section_of_the_debug_menu() -> void:
	var node: Node = add_child_autofree(TerrainReadout.new())
	assert_true(node is MarginContainer)


func test_the_probe_follows_the_cursor_it_is_bound_to() -> void:
	var readout := await _readout_for(Vector2i.ZERO)
	var realm := readout.owner as Realm
	realm.cursor.aim_at(Vector2i(-1, 1))
	assert_string_contains(readout.text(), "hex (-1, 1)")
