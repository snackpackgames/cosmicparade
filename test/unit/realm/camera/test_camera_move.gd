extends GutTest

const SCENE := preload("res://realm/camera/realm_camera.tscn")
const STEP := 1.0 / 60.0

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


func _run(push: Vector2, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		move.apply(push, STEP)


func test_it_starts_slowly() -> void:
	var start := rig.position
	move.apply(Vector2(0, -1), 0.1)
	assert_gt(rig.position.distance_to(start), 0.0)
	assert_lt(rig.position.distance_to(start), 6.0 * 0.1, "slower than full speed at first")


func test_it_reaches_full_speed_in_a_moment() -> void:
	_run(Vector2(0, -1), 0.5)
	assert_almost_eq(move.velocity.length(), 6.0, 0.001)


func test_forward_moves_up_the_screen() -> void:
	_run(Vector2(0, -1), 0.5)
	assert_almost_eq(move.velocity.normalized(), _forward(), Vector3.ONE * 0.001)
	assert_eq(rig.position.y, 0.0, "the ground point stays on the ground")


func test_right_moves_along_the_camera_x() -> void:
	_run(Vector2(1, 0), 0.5)
	assert_almost_eq(
		move.velocity.normalized(), _flat(rig.camera().global_basis.x), Vector3.ONE * 0.001
	)


func test_diagonal_is_no_faster_than_straight() -> void:
	_run(Vector2(1, -1), 1.0)
	assert_almost_eq(move.velocity.length(), 6.0, 0.001)


func test_forward_follows_the_turned_camera() -> void:
	rig.rotation.y = PI / 2
	_run(Vector2(0, -1), 0.5)
	assert_almost_eq(move.velocity.normalized(), _forward(), Vector3.ONE * 0.001)


func test_it_glides_to_a_stop_after_release() -> void:
	_run(Vector2(0, -1), 0.5)
	var released_at := rig.position
	move.apply(Vector2.ZERO, STEP)
	assert_gt(rig.position.distance_to(released_at), 0.0, "it keeps gliding")
	_run(Vector2.ZERO, 1.0)
	assert_eq(move.velocity, Vector3.ZERO, "and then stops")
	var stopped_at := rig.position
	move.apply(Vector2.ZERO, STEP)
	assert_eq(rig.position, stopped_at)


func test_the_glide_is_short() -> void:
	_run(Vector2(0, -1), 0.5)
	var released_at := rig.position
	_run(Vector2.ZERO, 1.0)
	assert_lt(rig.position.distance_to(released_at), 1.5, "a slight glide, not a slide")


func test_input_disabled_leaves_it_still() -> void:
	rig.input_enabled = false
	var start := rig.position
	Input.action_press("camera_move_forward")
	move._process(0.5)
	assert_eq(rig.position, start)


func test_input_disabled_lets_it_glide_to_a_stop() -> void:
	_run(Vector2(0, -1), 0.5)
	rig.input_enabled = false
	Input.action_press("camera_move_forward")
	for i in 60:
		move._process(STEP)
	assert_eq(move.velocity, Vector3.ZERO, "a modal opening stops the camera, gently")


func test_input_enabled_moves_it() -> void:
	var start := rig.position
	Input.action_press("camera_move_forward")
	move._process(0.5)
	assert_ne(rig.position, start)
