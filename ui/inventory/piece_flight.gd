class_name PieceFlight
extends Control
## A piece going back into the Storeroom, made visible: its footprint glyph arcs from where the
## piece was to the showing Inventory shell, calls back as it lands, then frees itself. The arc is a
## quadratic Bézier whose control point is the midpoint lifted screen-up. The look and timing are
## placeholders.
## https://github.com/snackpackgames/cosmicparade/issues/326
## https://github.com/snackpackgames/cosmicparade/issues/336

const EDGE := 48
const SECONDS := 0.6
const ARC_HEIGHT := 120.0

var _from := Vector2.ZERO
var _control := Vector2.ZERO
var _to := Vector2.ZERO


## Starts a flight centred on `from` and landing centred on `to`. `landed` may be an invalid
## Callable when nothing needs to know.
static func launch(
	parent: Control, definition: PieceDefinition, from: Vector2, to: Vector2, landed: Callable
) -> PieceFlight:
	var flight := PieceFlight.new()
	flight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight.size = Vector2.ONE * EDGE
	flight._from = from
	flight._to = to
	flight._control = (from + to) / 2.0 + Vector2.UP * ARC_HEIGHT
	flight._move_to(0.0)
	parent.add_child(flight)
	var glyph := FootprintGlyph.new()
	glyph.custom_minimum_size = Vector2.ZERO
	glyph.size = flight.size
	glyph.show_piece(definition)
	flight.add_child(glyph)
	var tween := flight.create_tween()
	tween.tween_method(flight._move_to, 0.0, 1.0, SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(flight._land.bind(landed))
	return flight


# Places the flight's centre at `weight` along the arc.
func _move_to(weight: float) -> void:
	var centre := _from.lerp(_control, weight).lerp(_control.lerp(_to, weight), weight)
	position = centre - size / 2.0


func _land(landed: Callable) -> void:
	if landed.is_valid():
		landed.call()
	queue_free()
