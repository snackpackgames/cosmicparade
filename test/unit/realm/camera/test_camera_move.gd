extends GutTest

const SCENE := preload("res://realm/camera/realm_camera.tscn")

var rig: RealmCamera
var move: CameraMove


func before_each() -> void:
	rig = SCENE.instantiate()
	add_child_autofree(rig)
	move = rig.get_node("CameraMove")


func after_each() -> void:
	Input.action_release("camera_move_forward")


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z).normalized()


func _forward() -> Vector3:
	return _flat(-rig.camera().global_basis.z)


func test_forward_moves_up_the_screen() -> void:
	var start := rig.position
	var expected := start + _forward() * 3.0
	move.apply(Vector2(0, -1), 0.5)
	assert_almost_eq(rig.position, expected, Vector3.ONE * 0.001)
	assert_eq(rig.position.y, 0.0, "the ground point stays on the ground")


func test_right_moves_along_the_camera_x() -> void:
	var start := rig.position
	var expected := start + _flat(rig.camera().global_basis.x) * 6.0
	move.apply(Vector2(1, 0), 1.0)
	assert_almost_eq(rig.position, expected, Vector3.ONE * 0.001)


func test_diagonal_is_no_faster_than_straight() -> void:
	var start := rig.position
	move.apply(Vector2(1, -1), 1.0)
	assert_almost_eq(rig.position.distance_to(start), 6.0, 0.001)


func test_forward_follows_the_turned_camera() -> void:
	rig.rotation.y = PI / 2
	var start := rig.position
	var expected := start + _forward() * 6.0
	move.apply(Vector2(0, -1), 1.0)
	assert_almost_eq(rig.position, expected, Vector3.ONE * 0.001)


func test_input_disabled_leaves_it_still() -> void:
	rig.input_enabled = false
	var start := rig.position
	Input.action_press("camera_move_forward")
	move._process(0.5)
	assert_eq(rig.position, start)


func test_input_enabled_moves_it() -> void:
	var start := rig.position
	Input.action_press("camera_move_forward")
	move._process(0.5)
	assert_ne(rig.position, start)
