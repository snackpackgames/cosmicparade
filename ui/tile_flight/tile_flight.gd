class_name TileFlight
extends Control
## A fired tile flying from the Altar to the cabinet indicator: a small thumbnail tweened across
## the screen, which calls back as it lands and then frees itself.
## https://github.com/snackpackgames/cosmicparade/issues/240

const EDGE := 64
const SECONDS := 0.6
const THUMBNAIL := preload("res://ui/tile_thumbnail/tile_thumbnail.tscn")


## Starts a flight centred on `from` and landing centred on `to`. `landed` may be an invalid
## Callable when nothing needs to know.
static func launch(
	parent: Control, tile: Tile, from: Vector2, to: Vector2, landed: Callable
) -> TileFlight:
	var flight := TileFlight.new()
	flight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var half := Vector2.ONE * EDGE / 2.0
	flight.position = from - half
	flight.size = Vector2.ONE * EDGE
	parent.add_child(flight)
	var thumbnail: TileThumbnail = THUMBNAIL.instantiate()
	flight.add_child(thumbnail)
	thumbnail.edge = EDGE
	thumbnail.show_tile(tile)
	var tween := flight.create_tween()
	tween.tween_property(flight, "position", to - half, SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(flight._land.bind(landed))
	return flight


func _land(landed: Callable) -> void:
	if landed.is_valid():
		landed.call()
	queue_free()
