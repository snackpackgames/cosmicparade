extends GutTest
## The realm uses the camera rig, bounded by its board.
## https://github.com/snackpackgames/cosmicparade/issues/280

const REALM_SCENE := preload("res://realm/realm.tscn")


func _realm() -> Realm:
	return add_child_autofree(REALM_SCENE.instantiate())


func test_the_realm_camera_is_the_rig_camera() -> void:
	var realm := _realm()
	assert_eq(realm.camera, realm.camera_rig.camera())


# The test viewport is square, narrower than the game's 16:9 at the same vertical field of view, so
# a hex in view here is in view in the game too.
func test_the_opening_view_shows_the_whole_board_and_its_mooring() -> void:
	var realm := _realm()
	for hex in realm.board.hexes():
		var centre := HexCoordinates.center_of(hex)
		assert_true(realm.camera.is_position_in_frustum(centre), "%s should be in view" % hex)
	for hex in realm.state.geometry.mooring.hexes():
		var centre := HexCoordinates.center_of(hex)
		assert_true(realm.camera.is_position_in_frustum(centre), "pier %s should be in view" % hex)


func test_the_opening_view_starts_within_its_bound() -> void:
	var realm := _realm()
	var flat := realm.camera_rig.position * Vector3(1, 0, 1)
	assert_lte(flat.length(), realm.camera_rig.bounds().radius)


func test_the_radius_covers_the_board() -> void:
	var realm := _realm()
	assert_almost_eq(
		realm.camera_rig.bounds().radius, CameraBounds.radius_for(realm.board.hexes()), 0.0001
	)


# The bound is 60% of the furthest hex's reach, so the camera stops well short of the pier; what
# matters is that the pier can still be brought into view from as far as it may go.
func test_the_mooring_can_be_brought_into_view() -> void:
	var realm := _realm()
	var mooring := realm.state.geometry.mooring
	assert_not_null(mooring, "the realm opens with its Mooring")
	var bounds := realm.camera_rig.bounds()
	var furthest := 0.0
	for hex in mooring.hexes():
		var centre := HexCoordinates.center_of(hex)
		furthest = maxf(furthest, centre.length())
		realm.camera_rig.position = centre
		bounds.apply()
		assert_true(realm.camera.is_position_in_frustum(centre), "%s should be in view" % hex)
	assert_lt(bounds.radius, furthest, "the bound stops short of the pier's tip")


func test_the_radius_grows_with_the_realm() -> void:
	var realm := _realm()
	var before := realm.camera_rig.bounds().radius
	realm.balance.adherents = 1000
	realm.take_ring()
	assert_gt(realm.camera_rig.bounds().radius, before)


func test_a_modal_freezes_the_camera() -> void:
	var realm := _realm()
	realm._open_cabinet_screen(null)
	realm._process(0.0)
	assert_false(realm.camera_rig.input_enabled, "Q and E belong to the open screen")
	realm.cabinet_screen.close()
	realm._process(0.0)
	assert_true(realm.camera_rig.input_enabled)


func test_picking_follows_the_moved_camera() -> void:
	var realm := _realm()
	var hex := Vector2i(1, 0)
	var centre := HexCoordinates.center_of(hex)
	realm.camera_rig.position = centre
	realm.camera_rig.rotation.y = PI / 2
	await wait_physics_frames(2)
	var top := realm.board.hex_space(hex).top_height()
	var point := realm.camera.unproject_position(centre + Vector3(0, top, 0))
	assert_eq(realm.cursor.hex_under_pointer(realm.camera, point), hex)


func _motion_at(point: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = point
	return event


func test_moving_the_camera_reaims_a_resting_mouse() -> void:
	var realm := _realm()
	await wait_physics_frames(2)
	var hex := Vector2i(0, 0)
	var top := realm.board.hex_space(hex).top_height()
	var point := realm.camera.unproject_position(HexCoordinates.center_of(hex) + Vector3(0, top, 0))
	realm._unhandled_input(_motion_at(point))
	assert_eq(realm.cursor.targeted_hex, hex)
	realm.camera_rig.position += Vector3(3, 0, 0)
	realm._process(0.0)
	var under: Variant = realm.cursor.hex_under_pointer(realm.camera, point)
	assert_ne(under, hex, "the move should bring a different hex under the pointer")
	assert_eq(realm.cursor.targeted_hex, under, "the cursor follows what is under the mouse")


func test_a_stick_aimed_cursor_stays_put_when_the_camera_moves() -> void:
	var realm := _realm()
	await wait_physics_frames(2)
	var event := InputEventAction.new()
	event.action = &"realm_target_right"
	event.pressed = true
	realm._unhandled_input(event)
	var aimed := realm.cursor.targeted_hex
	realm.camera_rig.position += Vector3(3, 0, 0)
	realm._process(0.0)
	assert_eq(realm.cursor.targeted_hex, aimed)
