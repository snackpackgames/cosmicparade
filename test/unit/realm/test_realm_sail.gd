extends GutTest
## The three ways into the sail panel, and what keeps it shut.

const REALM_SCENE := preload("res://realm/realm.tscn")


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


# A travelling bag of twelve listed tiles, three copies of each base tile.
func _ready_bag(realm: Realm) -> void:
	var roster: TileRoster = Realm.TILE_ROSTER
	var bases: Array[Tile] = []
	for clay in roster.clays:
		for glaze in roster.glazes:
			bases.append(Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION))
	var bag := realm.cabinet.new_bag()
	for index in 4:
		realm.cabinet.add(bases[index], 3)
		for copy in 3:
			realm.cabinet.add_to_bag(bag, bases[index])
	assert_eq(realm.cabinet.mark_travel(bag), "")


func test_the_hud_button_opens_the_panel() -> void:
	var realm := await _realm()
	realm.parade_button.pressed.emit()
	assert_true(realm.sail_panel.is_open())
	assert_true(realm.is_modal_open())


func test_the_ring_entry_opens_the_panel() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.open_ring_under_cursor()
	realm.action_ring.chosen.emit(&"parade")
	assert_true(realm.sail_panel.is_open())


func test_a_press_on_the_ship_opens_the_panel() -> void:
	var realm := await _realm()
	await wait_physics_frames(2)
	var ship := realm.board.mooring_node().ship()
	var point := realm.camera.unproject_position(ship.global_position + Vector3(0, 0.3, 0))
	var motion := InputEventMouseMotion.new()
	motion.position = point
	realm._unhandled_input(motion)
	var press := InputEventAction.new()
	press.action = &"realm_lift_or_place"
	press.pressed = true
	realm._unhandled_input(press)
	assert_true(realm.sail_panel.is_open())


func test_with_no_travelling_bag_set_sail_is_refused() -> void:
	var realm := await _realm()
	realm.open_sail_panel()
	assert_true(realm.sail_panel.button().disabled)
	assert_ne(realm.sail_panel.refusal(), "")


func test_with_a_travelling_bag_set_sail_emits_once() -> void:
	var realm := await _realm()
	_ready_bag(realm)
	var count := [0]
	realm.sail_requested.connect(func() -> void: count[0] += 1)
	realm.open_sail_panel()
	assert_eq(realm.sail_panel.lines().size(), 1)
	realm.sail_panel.button().pressed.emit()
	assert_false(realm.sail_panel.is_open())
	assert_eq(count[0], 1)


func test_nothing_opens_mid_carry() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i(6, -4))
	realm.lift_mooring_under_cursor()
	assert_true(realm.carry.is_carrying())
	realm.open_sail_panel()
	assert_false(realm.sail_panel.is_open())


func test_a_ship_that_is_away_keeps_the_panel_shut_and_counts_as_modal() -> void:
	var realm := await _realm()
	realm.sailing = true
	assert_true(realm.is_modal_open())
	realm.open_sail_panel()
	assert_false(realm.sail_panel.is_open())
