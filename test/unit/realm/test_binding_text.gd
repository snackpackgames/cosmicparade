extends GutTest
## Bindings read as text, from the live InputMap, so the debug menu shows what the keys really are.

var _saved_events: Array[InputEvent] = []


func before_each() -> void:
	_saved_events = InputMap.action_get_events(&"debug_grant_adherents")


func after_each() -> void:
	InputMap.action_erase_events(&"debug_grant_adherents")
	for event in _saved_events:
		InputMap.action_add_event(&"debug_grant_adherents", event)
	if InputMap.has_action(&"test_unbound"):
		InputMap.erase_action(&"test_unbound")


func _key(physical_keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = physical_keycode
	return event


func test_a_physical_key_reads_as_its_key() -> void:
	assert_eq(BindingText.for_event(_key(KEY_7)), "7")


func test_mouse_buttons_read_by_name() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	assert_eq(BindingText.for_event(event), "Mouse Left")


func test_an_action_joins_every_binding() -> void:
	var text := BindingText.for_action(&"realm_lift_or_place")
	assert_string_contains(text, "Space")
	assert_string_contains(text, "Mouse Left")
	assert_string_contains(text, "Pad 0")
	assert_string_contains(text, " / ")


func test_an_unbound_action_says_so() -> void:
	InputMap.add_action(&"test_unbound")
	assert_eq(BindingText.for_action(&"test_unbound"), BindingText.UNBOUND)
	assert_eq(BindingText.for_action(&"no_such_action"), BindingText.UNBOUND)


func test_a_rebind_shows_up() -> void:
	InputMap.action_erase_events(&"debug_grant_adherents")
	InputMap.action_add_event(&"debug_grant_adherents", _key(KEY_P))
	assert_eq(BindingText.for_action(&"debug_grant_adherents"), "P")
