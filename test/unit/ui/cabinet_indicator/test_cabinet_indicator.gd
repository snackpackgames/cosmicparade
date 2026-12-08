extends GutTest

var _indicator: CabinetIndicator


func before_each() -> void:
	_indicator = load("res://ui/cabinet_indicator/cabinet_indicator.tscn").instantiate()
	add_child_autofree(_indicator)


func test_it_starts_at_zero() -> void:
	assert_eq(_indicator.text(), "Cabinet · 0")


func test_show_count_reads_the_total() -> void:
	_indicator.show_count(7)
	assert_eq(_indicator.text(), "Cabinet · 7")


func test_a_pulse_returns_to_its_size() -> void:
	_indicator.pulse()
	await wait_seconds(0.4)
	assert_almost_eq(_indicator.scale.x, 1.0, 0.001)


func test_the_target_is_its_centre() -> void:
	_indicator.size = Vector2(100, 40)
	_indicator.global_position = Vector2(10, 20)
	assert_eq(_indicator.target_position(), Vector2(60, 40))
