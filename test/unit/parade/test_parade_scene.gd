extends GutTest
## The parade scene: the ground beside the sidebar, and the carry verb placing drawn tiles (#357).

const PARADE_SCENE := preload("res://parade/parade.tscn")
const WIDTH := 1920.0
const HEIGHT := 1080.0

var _roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)


func _bag() -> BagSnapshot:
	var bag := BagSnapshot.new()
	bag.bag_name = "Test bag"
	for i in 12:
		bag.tiles.append(ParadeTestTiles.tile([Domain.Kind.FOREST]))
	return bag


## A parade past its landing, in its first turn, with three tiles drawn.
func _parade() -> Parade:
	var parade: Parade = PARADE_SCENE.instantiate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	parade.configure(
		load(ParadeGround.FIRST_PATH), [_bag()] as Array[BagSnapshot], _roster, rng
	)
	add_child_autofree(parade)
	parade.log_player.beat = 0.0
	parade.pageant.choose_bag(0)
	parade.act(parade.pageant.choose_objective(0))
	return parade


func _press(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


# The headless viewport is square, so the frame is judged at the game window's 16:9, with the
# camera's h_offset applied as Godot applies it: a shift along the camera's own x.
func _screen_point(camera: Camera3D, point: Vector3) -> Vector2:
	var projection := Projection.create_perspective(
		camera.fov, WIDTH / HEIGHT, camera.near, camera.far
	)
	var eye := camera.global_transform.translated_local(Vector3(camera.h_offset, camera.v_offset, 0))
	var view := eye.affine_inverse() * point
	var clip := projection * Vector4(view.x, view.y, view.z, 1.0)
	return Vector2(
		(clip.x / clip.w + 1.0) / 2.0 * WIDTH, (1.0 - clip.y / clip.w) / 2.0 * HEIGHT
	)


func test_the_whole_ground_is_left_of_the_sidebar() -> void:
	var parade := _parade()
	for hex in parade.pageant.board.hexes:
		for corner in HexCoordinates.corner_offsets():
			var point := _screen_point(parade.camera, ParadeLattice.center_of(hex) + corner)
			assert_between(point.x, 0.0, WIDTH - Parade.SIDEBAR_WIDTH, "x of %s" % hex)
			assert_between(point.y, 0.0, HEIGHT, "y of %s" % hex)


func test_lift_aim_and_place() -> void:
	var parade := _parade()
	assert_true(parade.lift(0))
	parade.cursor.aim_at(Vector2i(1, 0))
	parade._unhandled_input(_press(&"realm_lift_or_place"))
	assert_not_null(parade.pageant.board.tile_at(Vector2i(1, 0)))
	assert_false(parade.carry.is_carrying())
	assert_not_null(parade.ground_view.tile_node(Vector2i(1, 0)))


func test_the_tile_in_hand_rides_the_parade_lattice() -> void:
	var parade := _parade()
	parade.lift(0)
	parade.cursor.aim_at(Vector2i(2, -1))
	var held := parade.hand.position
	var centre := ParadeLattice.center_of(Vector2i(2, -1))
	assert_almost_eq(Vector2(held.x, held.z), Vector2(centre.x, centre.z), Vector2.ONE * 0.0001)


func test_an_occupied_hex_is_inert() -> void:
	var parade := _parade()
	parade.lift(0)
	parade.cursor.aim_at(Vector2i(1, 0))
	parade._unhandled_input(_press(&"realm_lift_or_place"))
	parade.lift(0)
	parade.cursor.aim_at(Vector2i(1, 0))
	parade._unhandled_input(_press(&"realm_lift_or_place"))
	assert_true(parade.carry.is_carrying())
	assert_true(parade.ground_view.space_at(Vector2i(1, 0)).refused)


func test_cancel_returns_the_tile_to_the_draw() -> void:
	var parade := _parade()
	parade.lift(0)
	parade._unhandled_input(_press(&"realm_cancel"))
	assert_eq(parade.pageant.drawn.size(), 3)
	assert_false(parade.carry.is_carrying())
	assert_null(parade.hand)


func test_aiming_previews() -> void:
	var parade := _parade()
	parade.lift(0)
	parade.cursor.aim_at(Vector2i(0, 0))
	parade._unhandled_input(_press(&"realm_lift_or_place"))
	assert_true(parade.lift(0))
	parade.cursor.aim_at(Vector2i(1, 0))
	var square := ParadeShape.create([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	assert_true(parade.ground_view.fusion_node(square).previewed)
	parade._unhandled_input(_press(&"realm_cancel"))
	assert_false(parade.ground_view.fusion_node(square).previewed)


func test_a_drawn_index_out_of_range_lifts_nothing() -> void:
	var parade := _parade()
	assert_false(parade.lift(3))
	assert_false(parade.carry.is_carrying())


func test_running_alone_builds_a_bag() -> void:
	var parade: Parade = add_child_autofree(PARADE_SCENE.instantiate())
	assert_eq(parade.pageant.bags.size(), 1)
	assert_eq(parade.pageant.bags[0].tiles.size(), 12)
	assert_true(parade.pageant.choose_bag(0))
	parade.log_player.beat = 0.0
	parade.act(parade.pageant.choose_objective(0))
	assert_eq(parade.pageant.drawn.size(), 3)
	assert_true(parade.lift(0))


func test_a_press_while_a_log_plays_only_finishes_it() -> void:
	var parade := _parade()
	parade.log_player.beat = 0.25
	parade.lift(0)
	parade.cursor.aim_at(Vector2i(1, 0))
	parade._unhandled_input(_press(&"realm_lift_or_place"))
	assert_true(parade.log_player.is_playing())
	var round_number := parade.pageant.round_number
	assert_false(parade.lift(0), "no lift while a log plays")
	parade._unhandled_input(_press(&"realm_lift_or_place"))
	assert_false(parade.log_player.is_playing())
	assert_eq(parade.pageant.round_number, round_number)
	assert_false(parade.carry.is_carrying())
	assert_null(parade.hand)
	assert_not_null(parade.ground_view.tile_node(Vector2i(1, 0)), "synced once done")


func test_choosing_a_row_lifts_its_tile() -> void:
	var parade := _parade()
	parade.sidebar.rows()[1].pressed.emit()
	assert_true(parade.carry.is_carrying())
	assert_eq(parade.hand.tile, parade.pageant.drawn[1])
	assert_eq(parade.sidebar.rows()[0].focus_mode, Control.FOCUS_NONE, "no focus while in hand")
	parade._unhandled_input(_press(&"realm_cancel"))
	assert_eq(parade.sidebar.rows()[0].focus_mode, Control.FOCUS_ALL)


func test_pass_and_withdraw_act_from_the_sidebar() -> void:
	var parade := _parade()
	parade.sidebar.pass_button.pressed.emit()
	assert_eq(parade.pageant.round_number, 2)
	assert_true(parade.sidebar.texts().has("Round 2 of 10"))
	parade.sidebar.withdraw_button.pressed.emit()
	assert_eq(parade.pageant.phase, Pageant.Phase.ENDED)


func test_passing_mid_carry_puts_the_tile_back_first() -> void:
	var parade := _parade()
	parade.lift(0)
	parade.sidebar.pass_button.pressed.emit()
	assert_false(parade.carry.is_carrying())
	assert_null(parade.hand)
	assert_eq(parade.pageant.round_number, 2)


func test_hovering_a_placed_tile_reads_it() -> void:
	var parade := _parade()
	parade.lift(0)
	parade.cursor.aim_at(Vector2i(1, 0))
	parade._unhandled_input(_press(&"realm_lift_or_place"))
	parade.cursor.aim_at(Vector2i(0, 0))
	assert_null(parade.sidebar.inspect_row())
	parade.cursor.aim_at(Vector2i(1, 0))
	assert_not_null(parade.sidebar.inspect_row())


func test_the_sidebar_is_disabled_while_a_log_plays() -> void:
	var parade := _parade()
	parade.log_player.beat = 0.25
	parade.sidebar.pass_button.pressed.emit()
	assert_true(parade.sidebar.pass_button.disabled)
	parade.log_player.finish()
	assert_false(parade.sidebar.pass_button.disabled)


func test_landing_picks_a_bag_then_an_objective() -> void:
	var parade: Parade = PARADE_SCENE.instantiate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	parade.configure(load(ParadeGround.FIRST_PATH), [_bag()] as Array[BagSnapshot], _roster, rng)
	add_child_autofree(parade)
	parade.log_player.beat = 0.0
	var blighted: Vector2i = parade.pageant.ground.starting_blight[0]
	assert_true(parade.ground_view.space_at(blighted).blighted, "the ground is shown on landing")
	parade.sidebar.choices()[0].pressed.emit()
	assert_eq(parade.pageant.phase, Pageant.Phase.CHOOSE_OBJECTIVE)
	parade.sidebar.choices()[0].pressed.emit()
	assert_eq(parade.pageant.phase, Pageant.Phase.TURN)
	assert_eq(parade.sidebar.rows().size(), 3)


func test_the_results_open_only_after_the_last_of_the_log() -> void:
	var parade := _parade()
	while parade.pageant.round_number < parade.pageant.ground.round_limit:
		parade.sidebar.pass_button.pressed.emit()
	assert_false(parade.results.is_open())
	parade.log_player.beat = 0.25
	var free: Array[Vector2i] = parade.pageant.board.hexes.filter(parade.pageant.can_place)
	parade.act(parade.pageant.place(0, free[0]))
	assert_eq(parade.pageant.phase, Pageant.Phase.ENDED)
	assert_true(parade.log_player.is_playing(), "the last placement takes beats")
	assert_false(parade.results.is_open(), "the ending still plays out")
	parade.log_player.finish()
	assert_true(parade.results.is_open())
	assert_eq(parade.results.lines()[0], "The rounds ran out")


func test_sail_home_finishes_with_the_result_once() -> void:
	var parade := _parade()
	var heard: Array[PageantResult] = []
	parade.finished.connect(func(result: PageantResult) -> void: heard.append(result))
	parade.sidebar.withdraw_button.pressed.emit()
	parade.results.finish()
	parade.results.sail_home.emit()
	parade.results.sail_home.emit()
	assert_eq(heard, [parade.pageant.result] as Array[PageantResult])
