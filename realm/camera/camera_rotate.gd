class_name CameraRotate
extends Node
## Turns its parent `RealmCamera` around the vertical axis only, from keys, triggers or a
## middle-mouse drag. Tilt and roll never change.

@export var turn_speed := 90.0
@export var drag_degrees_per_pixel := 0.3


func _process(delta: float) -> void:
	if not _rig().input_enabled:
		return
	apply(Input.get_axis("camera_rotate_right", "camera_rotate_left"), delta)


# Not marked handled: the realm also reads mouse motion, to aim the cursor.
func _unhandled_input(event: InputEvent) -> void:
	if not _rig().input_enabled:
		return
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		drag(motion.relative.x)


## Positive `turn` turns left (counter-clockwise seen from above).
func apply(turn: float, delta: float) -> void:
	_rig().rotation.y += deg_to_rad(turn * turn_speed * delta)


## Dragging right turns as `camera_rotate_right` does.
func drag(pixels_x: float) -> void:
	_rig().rotation.y -= deg_to_rad(pixels_x * drag_degrees_per_pixel)


func _rig() -> RealmCamera:
	return get_parent()
