class_name CleanseMeter
extends Control
## How clean the ground is, 0 to 100, with a notch at the target that wins the pageant.

const TRACK := Color(0.2, 0.18, 0.26)
const FILL := Color("7fc46a")
const NOTCH := Color("fff0a0")

var value := 0.0:
	set(new_value):
		value = clampf(new_value, 0.0, 100.0)
		queue_redraw()
var target := 100.0:
	set(new_target):
		target = clampf(new_target, 0.0, 100.0)
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(0, 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), TRACK)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * value / 100.0, size.y)), FILL)
	var notch := size.x * target / 100.0
	draw_line(Vector2(notch, -2), Vector2(notch, size.y + 2), NOTCH, 2.0)
