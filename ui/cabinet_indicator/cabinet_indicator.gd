class_name CabinetIndicator
extends PanelContainer
## The cabinet's running total in the corner of the realm. A fired tile flies here, and the
## indicator pulses as it lands.
## https://github.com/snackpackgames/cosmicparade/issues/240

const PULSE_SCALE := 1.15
const PULSE_SECONDS := 0.3

@onready var _label: Label = $Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_count(0)


func show_count(total: int) -> void:
	_label.text = "Cabinet · %d" % total


func text() -> String:
	return _label.text


func pulse() -> void:
	pivot_offset = size / 2.0
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * PULSE_SCALE, PULSE_SECONDS / 2.0)
	tween.tween_property(self, "scale", Vector2.ONE, PULSE_SECONDS / 2.0)


## Where a flight lands: the indicator's global centre.
func target_position() -> Vector2:
	return global_position + size / 2.0
