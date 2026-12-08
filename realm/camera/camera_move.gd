class_name CameraMove
extends Node
## Moves its parent `RealmCamera` across the ground, relative to the way the camera faces: forward
## is always "up the screen", however the rig has turned. It eases up to `speed` and, once let go,
## glides to a stop rather than halting dead.

@export var speed := 6.0
## Units/s² while pushed: full speed in about 0.2 s.
@export var acceleration := 30.0
## Units/s² once let go: a glide of about a third of a second.
@export var deceleration := 18.0

## The ground point's current world-space velocity, in units/s.
var velocity := Vector3.ZERO


# Disabled input is a zero push rather than an early return, so a modal opening mid-move lets the
# camera glide to a stop instead of freezing it in motion and resuming the glide on close.
func _process(delta: float) -> void:
	var push := Vector2.ZERO
	if _rig().input_enabled:
		push = Input.get_vector(
			"camera_move_left", "camera_move_right", "camera_move_forward", "camera_move_back"
		)
	apply(push, delta)


## `push.x` is right and `push.y` is back, as `Input.get_vector` gives them. Limited to length 1,
## so a diagonal is no faster than a straight move.
func apply(push: Vector2, delta: float) -> void:
	var rig := _rig()
	var view := rig.camera().global_basis
	var forward := Vector3(-view.z.x, 0.0, -view.z.z).normalized()
	var right := Vector3(view.x.x, 0.0, view.x.z).normalized()
	var limited := push.limit_length(1.0)
	var target := (right * limited.x - forward * limited.y) * speed
	var rate := deceleration if target.is_zero_approx() else acceleration
	velocity = velocity.move_toward(target, rate * delta)
	rig.position += velocity * delta


func _rig() -> RealmCamera:
	return get_parent()
