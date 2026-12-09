extends GutTest
## The hex cursor: one targeted hex, whatever device moved it.

const BOARD_SCENE := preload("res://realm/board/realm_board.tscn")


func test_the_cursor_starts_on_the_origin() -> void:
	assert_eq(autofree(HexCursor.new()).targeted_hex, Vector2i.ZERO)


func test_aiming_moves_the_target_and_announces_it() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	watch_signals(cursor)
	cursor.aim_at(Vector2i(2, -1))
	assert_eq(cursor.targeted_hex, Vector2i(2, -1))
	assert_signal_emitted_with_parameters(cursor, "targeted_hex_changed", [Vector2i(2, -1)])


func test_aiming_at_the_same_hex_announces_nothing() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	cursor.aim_at(Vector2i(2, -1))
	watch_signals(cursor)
	cursor.aim_at(Vector2i(2, -1))
	assert_signal_not_emitted(cursor, "targeted_hex_changed")


func test_every_push_resolves_to_one_of_the_six_directions() -> void:
	for degrees in 360:
		var push := Vector2.RIGHT.rotated(deg_to_rad(degrees))
		assert_true(
			HexCoordinates.DIRECTIONS.has(HexCursor.nearest_direction(push)),
			"%d degrees" % degrees
		)


func test_a_push_straight_at_a_direction_picks_that_direction() -> void:
	for direction: Vector2i in HexCoordinates.DIRECTIONS:
		var center := HexCoordinates.center_of(direction)
		assert_eq(HexCursor.nearest_direction(Vector2(center.x, center.z)), direction)


func test_a_zero_push_does_not_move_the_target() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	cursor.step(Vector2.ZERO)
	assert_eq(cursor.targeted_hex, Vector2i.ZERO)


func test_stepping_moves_one_hex_at_a_time() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	var center := HexCoordinates.center_of(Vector2i(1, 0))
	cursor.step(Vector2(center.x, center.z))
	assert_eq(cursor.targeted_hex, Vector2i(1, 0))
	assert_eq(HexCoordinates.distance(Vector2i.ZERO, cursor.targeted_hex), 1)


func test_the_pointer_ray_hits_realm_space_only() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	cursor.pick_mask = 1
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	board.set_layout([Vector2i.ZERO] as Array[Vector2i], [] as Array[PlacedWing], null)
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.position = Vector3(0, 5, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	await wait_physics_frames(2)
	var viewport_center := camera.get_viewport().get_visible_rect().size / 2.0
	assert_eq(cursor.hex_under_pointer(camera, viewport_center), Vector2i.ZERO)


## `adr/0015`: a hex under a wing answers in board coordinates. The anchor is away from the
## origin on purpose -- an origin anchor makes the wing's frame the identity and hides a
## wing-local coordinate leaking through the physics round-trip.
func test_the_pointer_ray_over_a_wing_hex_returns_its_board_coordinate() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	cursor.pick_mask = 1
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	var wing := PlacedWing.new(
		preload("res://data/realm/wing_shape/triangle.tres"), 0, Vector2i(5, -1)
	)
	board.set_layout([Vector2i.ZERO] as Array[Vector2i], [wing] as Array[PlacedWing], null)
	var target := Vector2i(6, -1)
	var centre := HexCoordinates.center_of(target)
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.position = Vector3(centre.x, 5, centre.z)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	await wait_physics_frames(2)
	var viewport_center := camera.get_viewport().get_visible_rect().size / 2.0
	assert_eq(cursor.hex_under_pointer(camera, viewport_center), target)


func test_a_collider_without_the_hex_property_is_no_hex() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	cursor.pick_mask = 1
	var body: StaticBody3D = add_child_autofree(StaticBody3D.new())
	body.collision_layer = 1
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	body.add_child(collision)
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.position = Vector3(0, 5, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	await wait_physics_frames(2)
	var viewport_center := camera.get_viewport().get_visible_rect().size / 2.0
	assert_null(cursor.hex_under_pointer(camera, viewport_center))


func test_a_pointer_ray_masked_off_the_hexes_layer_returns_null() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	cursor.pick_mask = 2
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	board.set_layout([Vector2i.ZERO] as Array[Vector2i], [] as Array[PlacedWing], null)
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.position = Vector3(0, 5, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	await wait_physics_frames(2)
	var viewport_center := camera.get_viewport().get_visible_rect().size / 2.0
	assert_null(cursor.hex_under_pointer(camera, viewport_center))


func test_the_pointer_over_open_ground_finds_the_hex_on_the_ground_plane() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	var target := Vector2i(7, -3)
	var centre := HexCoordinates.center_of(target)
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.position = Vector3(centre.x, 5, centre.z)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	await wait_physics_frames(2)
	var viewport_center := camera.get_viewport().get_visible_rect().size / 2.0
	assert_null(cursor.hex_under_pointer(camera, viewport_center), "no board there")
	assert_eq(cursor.hex_on_ground(camera, viewport_center), target)


func test_a_pointer_above_the_horizon_finds_no_ground() -> void:
	var cursor: HexCursor = add_child_autofree(HexCursor.new())
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.position = Vector3(0, 5, 0)
	camera.rotation_degrees = Vector3(30, 0, 0)
	await wait_physics_frames(1)
	var viewport_center := camera.get_viewport().get_visible_rect().size / 2.0
	assert_null(cursor.hex_on_ground(camera, viewport_center))
