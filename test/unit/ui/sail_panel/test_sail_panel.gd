extends GutTest
## The sail panel lists the travelling bags and sets sail, or says why it can't.

const PANEL := preload("res://ui/sail_panel/sail_panel.tscn")


func _panel() -> SailPanel:
	var panel: SailPanel = add_child_autofree(PANEL.instantiate())
	await wait_frames(1)
	return panel


func _bag(bag_name: String, size: int) -> BagSnapshot:
	var bag := BagSnapshot.new()
	bag.bag_name = bag_name
	bag.tiles.resize(size)
	return bag


func test_it_lists_one_line_per_bag() -> void:
	var panel := await _panel()
	panel.open([_bag("Bag 1", 12), _bag("Bag 2", 15)] as Array[BagSnapshot])
	assert_true(panel.is_open())
	assert_eq(panel.lines(), ["Bag 1 · 12 tiles", "Bag 2 · 15 tiles"] as Array[String])
	assert_eq(panel.refusal(), "")
	assert_false(panel.button().disabled)


func test_with_no_bags_set_sail_is_disabled_with_the_refusal() -> void:
	var panel := await _panel()
	panel.open([] as Array[BagSnapshot])
	assert_true(panel.button().disabled)
	assert_eq(
		panel.refusal(), "No bag is ready to travel. Mark a valid bag in your bags."
	)


func test_pressing_set_sail_closes_and_emits_once() -> void:
	var panel := await _panel()
	var count := [0]
	panel.set_sail.connect(func() -> void: count[0] += 1)
	panel.open([_bag("Bag 1", 12)] as Array[BagSnapshot])
	panel.button().pressed.emit()
	panel.button().pressed.emit()
	assert_false(panel.is_open())
	assert_eq(count[0], 1)


func test_a_disabled_press_emits_nothing() -> void:
	var panel := await _panel()
	watch_signals(panel)
	panel.open([] as Array[BagSnapshot])
	panel.button().pressed.emit()
	assert_signal_not_emitted(panel, "set_sail")
	assert_true(panel.is_open())


func test_reopening_replaces_the_lines() -> void:
	var panel := await _panel()
	panel.open([_bag("Bag 1", 12)] as Array[BagSnapshot])
	panel.close()
	panel.open([_bag("Bag 2", 13)] as Array[BagSnapshot])
	await wait_frames(1)
	assert_eq(panel.lines(), ["Bag 2 · 13 tiles"] as Array[String])
