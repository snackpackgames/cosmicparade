extends GutTest

const SCENE := preload("res://realm/camera/realm_camera.tscn")

var rig: RealmCamera


func before_each() -> void:
	rig = SCENE.instantiate()
	add_child_autofree(rig)


func test_radius_for_a_disc() -> void:
	var expected := (HexCoordinates.center_of(Vector2i(2, 0)).length() + sqrt(3.0)) * 0.6
	assert_almost_eq(
		CameraBounds.radius_for(HexCoordinates.disc(Vector2i.ZERO, 2)), expected, 0.0001
	)


func test_root_outside_is_clamped_to_the_radius() -> void:
	rig.bounds().radius = 5.0
	rig.position = Vector3(10, 0, 0)
	rig.bounds().apply()
	assert_almost_eq(rig.position, Vector3(5, 0, 0), Vector3.ONE * 0.0001)


func test_root_inside_is_untouched() -> void:
	rig.bounds().radius = 5.0
	rig.position = Vector3(1, 0, 2)
	rig.bounds().apply()
	assert_eq(rig.position, Vector3(1, 0, 2))


func test_a_smaller_radius_pulls_the_root_back() -> void:
	rig.bounds().radius = 10.0
	rig.position = Vector3(4, 0, 3)
	rig.bounds().apply()
	rig.bounds().radius = 2.0
	rig.bounds().apply()
	assert_almost_eq(rig.position, Vector3(1.6, 0, 1.2), Vector3.ONE * 0.0001)


func test_bounds_run_after_the_movers() -> void:
	assert_gt(rig.bounds().process_priority, rig.get_node("CameraMove").process_priority)
	assert_gt(rig.bounds().process_priority, rig.get_node("CameraRotate").process_priority)
