extends GutTest
## The debug menu: a collapsible panel on the left edge holding the readouts, a button per debug
## action and every control, all with their live bindings.

const MENU_SCENE := preload("res://realm/debug_menu.tscn")

var _menu: DebugMenu
var _saved_glaze: Array[InputEvent] = []


func before_each() -> void:
	_saved_glaze = InputMap.action_get_events(&"realm_toggle_glaze")
	_menu = add_child_autofree(MENU_SCENE.instantiate())


func after_each() -> void:
	InputMap.action_erase_events(&"realm_toggle_glaze")
	for event in _saved_glaze:
		InputMap.action_add_event(&"realm_toggle_glaze", event)


func _show_actions() -> void:
	_menu.show_debug_actions(RealmDebugActions.ALL, RealmDebugActions.CURSOR)


func _press_toggle() -> void:
	var event := InputEventAction.new()
	event.action = &"debug_toggle_menu"
	event.pressed = true
	_menu._unhandled_input(event)


func test_it_starts_expanded() -> void:
	assert_false(_menu.is_collapsed())
	assert_true(_menu.get_node("%Body").visible)


func test_collapse_hides_the_body_and_expand_shows_it() -> void:
	_menu.set_collapsed(true)
	assert_true(_menu.is_collapsed())
	assert_false(_menu.get_node("%Body").visible)
	_menu.set_collapsed(false)
	assert_true(_menu.get_node("%Body").visible)


func test_the_toggle_key_collapses_and_expands() -> void:
	_press_toggle()
	assert_eq(_menu.is_collapsed(), OS.is_debug_build())
	_press_toggle()
	assert_false(_menu.is_collapsed())


func test_each_action_gets_a_button_with_its_binding() -> void:
	_show_actions()
	var button := _menu.action_button(&"debug_grant_adherents")
	assert_string_contains(button.text, "Grant adherents")
	assert_string_contains(button.text, "[7]")
	assert_eq(_menu.get_node("%Actions").get_child_count(), RealmDebugActions.ALL.size())


func test_a_button_requests_its_action() -> void:
	_show_actions()
	watch_signals(_menu)
	_menu.action_button(&"debug_take_ring").pressed.emit()
	assert_signal_emitted_with_parameters(_menu, "debug_action_requested", [&"debug_take_ring"])


func test_cursor_actions_explain_their_target() -> void:
	_show_actions()
	assert_eq(_menu.action_button(&"debug_lift_wing").tooltip_text, DebugMenu.CURSOR_TOOLTIP)
	assert_eq(_menu.action_button(&"debug_take_ring").tooltip_text, "")


func test_an_absent_action_has_no_button() -> void:
	_show_actions()
	assert_null(_menu.action_button(&"realm_cancel"))


func test_controls_list_every_game_action_and_no_debug_one() -> void:
	var text := _menu.controls_text()
	assert_string_contains(text, "Realm")
	assert_string_contains(text, "Toggle glaze  Z")
	assert_string_contains(text, "Camera")
	assert_string_contains(text, "Bag")
	assert_false(text.to_lower().contains("debug"))
	assert_false(text.contains("Ui "))


func test_expanding_shows_a_rebind() -> void:
	_menu.set_collapsed(true)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	InputMap.action_erase_events(&"realm_toggle_glaze")
	InputMap.action_add_event(&"realm_toggle_glaze", key)
	_menu.set_collapsed(false)
	assert_string_contains(_menu.controls_text(), "Toggle glaze  G")


func test_readouts_refresh_while_collapsed() -> void:
	_menu.set_collapsed(true)
	var balance := AdherentBalance.new()
	balance.grant(42)
	var state := RealmState.new(RealmGeometry.new())
	_menu.readout.refresh(AltarReading.new(), balance, Swell.new(state, balance))
	assert_string_contains(_menu.readout.text(), "Adherents 42")


func test_the_panel_stops_clicks() -> void:
	var panel: Control = _menu.get_node("%Panel")
	assert_eq(panel.mouse_filter, Control.MOUSE_FILTER_STOP)


func test_the_panel_clears_the_requirement_list() -> void:
	var panel: Control = _menu.get_node("%Panel")
	assert_true(panel.offset_top >= DebugMenu.PANEL_TOP)
	assert_eq(DebugMenu.PANEL_TOP, 232.0)
