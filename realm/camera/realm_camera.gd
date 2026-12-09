class_name RealmCamera
extends Node3D
## The realm's camera rig. This root is the camera's ground point: the behaviour nodes under it move
## and turn it, and the `Camera3D` rides at a fixed height and tilt above it. Only the root moves or
## turns; the camera's own transform never changes.
## Design: `documentation/plans/2026-12-08-realm-camera-design.md`.

## Off while the realm has a modal open, so keys owned by that screen do not also steer the camera.
## Bounds still apply when it is off.
var input_enabled := true


func camera() -> Camera3D:
	return %Camera3D


func bounds() -> CameraBounds:
	return $CameraBounds
