extends GutTest
## The action ring: one focusable button per verb, disabled with a reason when unavailable.

const RING_SCENE := preload("res://ui/action_ring/action_ring.tscn")


func _entries() -> Array[ActionRingEntry]:
	return [
		ActionRingEntry.make(&"summon", "Summon", "No entities to summon yet"),
		ActionRingEntry.make(&"fire", "Fire"),
		ActionRingEntry.make(&"carry", "Carry"),
	]


func _ring() -> ActionRing:
	var ring: ActionRing = add_child_autofree(RING_SCENE.instantiate())
	ring.open(Vector2(300, 300), _entries())
	await wait_frames(1)
	return ring


func _button(ring: ActionRing, label: String) -> Button:
	for child in ring.get_children():
		if child is Button and child.text == label:
			return child
	return null


func test_open_lays_one_button_per_entry_and_focuses_the_first_enabled() -> void:
	var ring := await _ring()
	assert_true(ring.is_open())
	assert_not_null(_button(ring, "Summon"))
	assert_true(_button(ring, "Summon").disabled)
	assert_eq(_button(ring, "Summon").tooltip_text, "No entities to summon yet")
	assert_eq(ring.get_viewport().gui_get_focus_owner(), _button(ring, "Fire"))


func test_choosing_an_enabled_entry_emits_chosen_and_closes() -> void:
	var ring := await _ring()
	watch_signals(ring)
	_button(ring, "Fire").pressed.emit()
	assert_signal_emitted_with_parameters(ring, "chosen", [&"fire"])
	assert_false(ring.is_open())


func test_cancel_closes_without_choosing() -> void:
	var ring := await _ring()
	watch_signals(ring)
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	ring._input(cancel)
	assert_signal_emitted(ring, "closed")
	assert_signal_not_emitted(ring, "chosen")
	assert_false(ring.is_open())

