class_name FeatureBody
extends StaticBody3D
## One placed terrain feature: it draws itself, carries its own collision on `terrain_feature`, and
## grows in or fades out over `TRANSITION`, reversing from where it is when interrupted.
## Local frame: the origin is the seam midpoint at the facing hex's top, +Z points out of that hex.
## https://github.com/snackpackgames/cosmicparade/issues/187
## https://github.com/snackpackgames/cosmicparade/issues/191

const TRANSITION := 0.2
## Never exactly zero: a singular basis on a physics body is an engine error.
const HIDDEN_SCALE := 0.001

var _tween: Tween
var _vanishing := false


func _ready() -> void:
	scale.x = HIDDEN_SCALE
	scale.z = HIDDEN_SCALE


func appear() -> void:
	_vanishing = false
	_tween_to(1.0)


## Shrinks away and frees the node when it is gone.
func vanish() -> void:
	_vanishing = true
	_tween_to(HIDDEN_SCALE)
	_tween.finished.connect(queue_free)


func is_vanishing() -> bool:
	return _vanishing


# Only x and z move, so a `scale.y` set for a drop survives.
func _tween_to(target: float) -> void:
	if _tween != null:
		_tween.kill()
	var span := absf(target - scale.x) / (1.0 - HIDDEN_SCALE)
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector3(target, scale.y, target), TRANSITION * span)
