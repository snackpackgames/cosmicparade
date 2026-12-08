class_name CameraMove
extends Node
## Moves its parent `RealmCamera` across the ground, relative to the way the camera faces: forward
## is always "up the screen", however the rig has turned.

@export var speed := 6.0


func _process(delta: float) -> void:
	if not _rig().input_enabled:
		return
	apply(
		Input.get_vector(
			"camera_move_left", "camera_move_right", "camera_move_forward", "camera_move_back"
		),
		delta
	)


## `push.x` is right and `push.y` is back, as `Input.get_vector` gives them. Limited to length 1,
## so a diagonal is no faster than a straight move.
func apply(push: Vector2, delta: float) -> void:
	var rig := _rig()
	var view := rig.camera().global_basis
	var forward := Vector3(-view.z.x, 0.0, -view.z.z).normalized()
	var right := Vector3(view.x.x, 0.0, view.x.z).normalized()
	var limited := push.limit_length(1.0)
	rig.position += (right * limited.x - forward * limited.y) * speed * delta


func _rig() -> RealmCamera:
	return get_parent()
