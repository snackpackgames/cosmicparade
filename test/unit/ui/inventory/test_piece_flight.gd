extends GutTest
## A piece returning to the Storeroom: a footprint glyph arcing from where the piece was to the
## showing Inventory shell, which calls back as it lands and then frees itself.
## https://github.com/snackpackgames/cosmicparade/issues/336

const BENCH := preload("res://data/realm/furniture/fern_bench.tres")


func _layer() -> Control:
	var layer: Control = add_child_autofree(Control.new())
	layer.size = Vector2(1000, 800)
	return layer


func test_a_flight_lands_and_frees_itself() -> void:
	var landings: Array[int] = []
	var flight := PieceFlight.launch(
		_layer(), BENCH, Vector2(100, 400), Vector2(700, 400), func() -> void: landings.append(1)
	)
	assert_true(flight.get_child(0) is FootprintGlyph)
	await wait_seconds(PieceFlight.SECONDS + 0.2)
	assert_eq(landings.size(), 1)
	assert_false(is_instance_valid(flight))


func test_the_flight_arcs_above_the_straight_line() -> void:
	var from := Vector2(100, 400)
	var to := Vector2(700, 400)
	var flight := PieceFlight.launch(_layer(), BENCH, from, to, Callable())
	await wait_seconds(PieceFlight.SECONDS / 2.0)
	var centre := flight.position + flight.size / 2.0
	assert_lt(centre.y, (from.y + to.y) / 2.0 - PieceFlight.ARC_HEIGHT / 4.0)


func test_the_flight_starts_centred_on_from() -> void:
	var flight := PieceFlight.launch(_layer(), BENCH, Vector2(100, 400), Vector2(700, 400),
			Callable())
	assert_eq(flight.size, Vector2.ONE * PieceFlight.EDGE)
	assert_eq(flight.position + flight.size / 2.0, Vector2(100, 400))
