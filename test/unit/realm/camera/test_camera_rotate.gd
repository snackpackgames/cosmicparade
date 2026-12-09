extends GutTest

const SCENE := preload("res://realm/camera/realm_camera.tscn")

var rig: RealmCamera
var rotate: CameraRotate


func before_each() -> void:
	rig = SCENE.instantiate()
	add_child_autofree(rig)
	rotate = rig.get_node("CameraRotate")


func test_rotate_left_turns_counter_clockwise() -> void:
	rotate.apply(1.0, 0.5)
	assert_almost_eq(rig.rotation.y, deg_to_rad(45.0), 0.0001)


func test_only_y_turns() -> void:
	var local := rig.camera().transform
	rotate.apply(-1.0, 0.3)
	assert_eq(rig.rotation.x, 0.0)
	assert_eq(rig.rotation.z, 0.0)
	assert_eq(rig.camera().transform, local, "only the root turns")


func test_middle_drag_turns_by_pixels() -> void:
	rotate.drag(100.0)
	assert_almost_eq(rig.rotation.y, -deg_to_rad(30.0), 0.0001)


func test_full_turn_is_allowed() -> void:
	var facing := -rig.camera().global_basis.z
	rotate.apply(1.0, 4.0)
	assert_almost_eq(-rig.camera().global_basis.z, facing, Vector3.ONE * 0.001)


func test_middle_drag_is_ignored_while_input_is_disabled() -> void:
	rig.input_enabled = false
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(100, 0)
	event.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	rotate._unhandled_input(event)
	assert_eq(rig.rotation.y, 0.0)


func test_middle_drag_event_turns() -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(100, 0)
	event.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	rotate._unhandled_input(event)
	assert_almost_eq(rig.rotation.y, -deg_to_rad(30.0), 0.0001)


func test_motion_without_the_middle_button_does_not_turn() -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(100, 0)
	rotate._unhandled_input(event)
	assert_eq(rig.rotation.y, 0.0)
