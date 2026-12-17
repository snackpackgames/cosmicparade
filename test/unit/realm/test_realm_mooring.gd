extends GutTest
## Every realm starts with the Shipyard Mooring: a pier kept clear by its fixture, whose ring offers
## Parade (disabled), Bags and Move.

const REALM_SCENE := preload("res://realm/realm.tscn")
const START_HEXES: Array[Vector2i] = [
	Vector2i(4, -2), Vector2i(5, -3), Vector2i(6, -4), Vector2i(6, -5), Vector2i(7, -4)
]
## Rooted outside the west rim with the stem running along (-1, 0).
const WEST_ANCHOR := Vector2i(-4, 2)
const WEST_STEPS := 4


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func _press(realm: Realm, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	realm._unhandled_input(event)


func _ring_button(realm: Realm, label: String) -> Button:
	for child in realm.action_ring.get_children():
		if child is Button and child.text == label:
			return child
	return null


func _labels(realm: Realm) -> Array[String]:
	var result: Array[String] = []
	for child in realm.action_ring.get_children():
		if child is Button:
			result.append(child.text)
	return result


# Aims the carry so the pier's root lands on `anchor` at `steps`, whatever hex it was grabbed by.
func _aim_root(realm: Realm, anchor: Vector2i, steps: int) -> void:
	while realm.carry.orientation != steps:
		realm.carry.rotate_once()
	var grab := realm.carry.carriable.grab_offset
	realm.cursor.aim_at(anchor + HexCoordinates.rotate(grab, steps))


func test_a_new_realm_has_the_pier_and_its_fixture() -> void:
	var realm := await _realm()
	for hex in START_HEXES:
		assert_true(realm.board.hexes().has(hex), "board has %s" % hex)
		assert_eq(realm.state.occupant_at(hex), realm.state.mooring_fixture)
	assert_not_null(realm.board.mooring_node())


func test_selecting_a_pier_hex_opens_parade_bags_and_move() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	assert_true(realm.open_ring_under_cursor())
	assert_eq(_labels(realm), ["Parade", "Bags", "Move"] as Array[String])


func test_parade_shows_disabled_with_its_reason() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.open_ring_under_cursor()
	var parade := _ring_button(realm, "Parade")
	assert_true(parade.disabled)
	assert_eq(parade.tooltip_text, "No parade grounds charted yet")
	assert_false(_ring_button(realm, "Move").disabled)
	assert_false(_ring_button(realm, "Bags").disabled)


func test_move_lifts_the_pier_and_a_legal_place_moves_it_with_its_fixture() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.open_ring_under_cursor()
	realm.action_ring.chosen.emit(&"move")
	assert_true(realm.carry.is_carrying())
	for hex in START_HEXES:
		assert_false(realm.state.geometry.has_hex(hex), "%s is lifted" % hex)
		assert_null(realm.state.occupant_at(hex))
	assert_true(realm.state.geometry.can_moor(WEST_STEPS, WEST_ANCHOR), "the chosen site is legal")
	_aim_root(realm, WEST_ANCHOR, WEST_STEPS)
	assert_true(realm.carry.place())
	assert_eq(realm.state.geometry.mooring.anchor, WEST_ANCHOR)
	assert_eq(realm.state.occupant_at(WEST_ANCHOR), realm.state.mooring_fixture)
	assert_null(realm.state.occupant_at(Vector2i(4, -2)))
	assert_true(realm.board.hexes().has(WEST_ANCHOR))
	assert_false(realm.board.hexes().has(Vector2i(4, -2)))


func test_an_illegal_place_is_refused_and_keeps_it_in_hand() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	_aim_root(realm, Vector2i(9, 0), 1)
	assert_false(realm.carry.place())
	assert_true(realm.carry.is_carrying())


func test_cancelling_a_move_puts_the_pier_back() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	_aim_root(realm, WEST_ANCHOR, WEST_STEPS)
	_press(realm, &"realm_cancel")
	assert_false(realm.carry.is_carrying())
	for hex in START_HEXES:
		assert_true(realm.board.hexes().has(hex))
		assert_eq(realm.state.occupant_at(hex), realm.state.mooring_fixture)
	assert_eq(realm.state.placements.count(realm.state.mooring_fixture), 1)


func test_no_furniture_can_stand_on_the_pier() -> void:
	var realm := await _realm()
	realm.lift_from_inventory(preload("res://data/realm/furniture/mushroom_stool.tres"))
	realm.cursor.aim_at(Vector2i(5, -3))
	assert_false(realm.carry.verdict().allowed)
	realm.carry.cancel()


func test_a_ring_swell_carries_the_pier_and_its_fixture_on_the_board() -> void:
	var realm := await _realm()
	realm.balance.grant(1000)
	realm.take_ring()
	assert_eq(realm.state.geometry.mooring.anchor, Vector2i(5, -3))
	assert_eq(realm.state.occupant_at(Vector2i(5, -3)), realm.state.mooring_fixture)
	assert_eq(realm.board.mooring_node().drawn_at(), Vector2i(5, -3))
	assert_eq(realm.board.hex_space(Vector2i(5, -3)).get_parent(), realm.board.mooring_node())


func _ship(realm: Realm) -> Ship:
	return realm.board.mooring_node().ship()


func _settle() -> void:
	await wait_seconds(Mooring.SHIP_FADE_SECONDS + 0.1)


func test_lifting_the_pier_fades_its_ship_out() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	await _settle()
	assert_eq(_ship(realm).shown(), 0.0, "the ship is gone while its pier is in hand")


func test_setting_the_pier_down_fades_its_ship_in_at_the_new_berth() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	await _settle()
	_aim_root(realm, WEST_ANCHOR, WEST_STEPS)
	assert_true(realm.carry.place())
	var ship := _ship(realm)
	assert_lt(ship.shown(), 0.5, "it comes back from faded, not with a pop")
	await _settle()
	assert_almost_eq(ship.shown(), 1.0, 0.001)
	var berth := HexCoordinates.center_of(
		WEST_ANCHOR + HexCoordinates.rotate(Mooring.SHIP_BERTH, WEST_STEPS)
	)
	assert_almost_eq(ship.global_position.x, berth.x, 0.001)
	assert_almost_eq(ship.global_position.z, berth.z, 0.001)


func test_cancelling_a_move_fades_the_ship_back_in() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	await _settle()
	_press(realm, &"realm_cancel")
	await _settle()
	assert_almost_eq(_ship(realm).shown(), 1.0, 0.001)


func _corner_keys(hexes: Array[Vector2i]) -> Dictionary:
	var keys := {}
	for hex in hexes:
		for offset in HexCoordinates.corner_offsets():
			var corner := HexCoordinates.center_of(hex) + offset
			keys[Vector2i(roundi(corner.x * 1000.0), roundi(corner.z * 1000.0))] = true
	return keys


func _post_key(post: MeshInstance3D) -> Vector2i:
	return Vector2i(roundi(post.global_position.x * 1000.0), roundi(post.global_position.z * 1000.0))


func test_the_posts_follow_a_move() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	_aim_root(realm, WEST_ANCHOR, WEST_STEPS)
	assert_true(realm.carry.place())
	await wait_process_frames(1)
	var posts := realm.board.mooring_node().posts()
	assert_gt(posts.size(), 0)
	var west := _corner_keys(realm.state.geometry.mooring_hexes())
	var start := _corner_keys(START_HEXES)
	for post in posts:
		assert_true(west.has(_post_key(post)), "on the pier where it now stands")
		assert_false(start.has(_post_key(post)), "nothing left where it stood")


func test_posts_fade_with_the_ship() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	await _settle()
	for post in realm.board.mooring_node().posts():
		assert_false(post.visible, "gone while the pier is in hand")
	_aim_root(realm, WEST_ANCHOR, WEST_STEPS)
	realm.carry.place()
	await _settle()
	for post in realm.board.mooring_node().posts():
		assert_true(post.visible)
		assert_almost_eq(post.transparency, 0.0, 0.001)


func test_posts_laid_mid_fade_take_the_fade() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	await wait_process_frames(2)
	var ship := _ship(realm)
	assert_gt(ship.shown(), 0.0, "the fade-out is still in flight")
	assert_lt(ship.shown(), 1.0, "the fade-out has started")
	_aim_root(realm, WEST_ANCHOR, WEST_STEPS)
	realm.carry.place()
	var posts := realm.board.mooring_node().posts()
	assert_gt(posts.size(), 0)
	for post in posts:
		assert_gt(post.transparency, 0.0, "not snapped to the open end of the fade")
		assert_lt(post.transparency, 1.0, "not snapped to the faded end of the fade")
		assert_almost_eq(post.transparency, 1.0 - ship.shown(), 0.001, "in step with the ship")


# The pier is the Mooring's look; its fixture keeps it clear and opens its ring, and draws nothing.
func test_the_fixture_draws_nothing_on_the_pier() -> void:
	var realm := await _realm()
	var fixture := realm.state.mooring_fixture
	assert_eq((fixture.get_node("Prisms") as PrismStack).prism_count(), 0)
	realm.cursor.aim_at(Vector2i(6, -4))
	assert_true(realm.open_ring_under_cursor(), "and still opens its ring")


# DEBUG ONLY: `=` opens the ship's sails, as a departure will, and folds them again.
func test_the_debug_key_opens_and_folds_the_sails() -> void:
	var realm := await _realm()
	_press(realm, &"debug_toggle_sails")
	await wait_seconds(Ship.UNFURL_SECONDS + 0.15)
	assert_true(_ship(realm).is_unfurled())
	_press(realm, &"debug_toggle_sails")
	await wait_seconds(Ship.UNFURL_SECONDS + 0.15)
	assert_almost_eq(_ship(realm).sail_open_amount(), 0.0, 0.001)


func test_a_ring_swell_lays_the_pier_posts_once() -> void:
	var realm := await _realm()
	realm.balance.grant(30)
	var mooring: Mooring = realm.board.mooring_node()
	watch_signals(mooring)
	realm.take_ring()
	assert_signal_emit_count(mooring, "posts_laid", 1)


func test_the_debug_key_reverses_an_unfurl_in_flight() -> void:
	var realm := await _realm()
	_press(realm, &"debug_toggle_sails")
	await wait_seconds(Ship.UNFURL_SECONDS / 2.0)
	var halfway := _ship(realm).sail_open_amount()
	assert_gt(halfway, 0.2, "the sails are on their way out")
	_press(realm, &"debug_toggle_sails")
	await wait_seconds(0.1)
	assert_lt(_ship(realm).sail_open_amount(), halfway)
	assert_false(_ship(realm).is_departing())


func test_the_debug_key_does_nothing_in_a_realm_with_no_mooring_node() -> void:
	var realm := await _realm()
	var node := realm.board.mooring_node()
	realm.board.remove_child(node)
	realm.board._mooring_node = null
	node.free()
	_press(realm, &"debug_toggle_sails")
	assert_null(realm.board.mooring_node())
