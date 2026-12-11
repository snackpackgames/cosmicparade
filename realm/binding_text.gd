class_name BindingText
extends RefCounted
## DEBUG ONLY. An action's bindings as short readable text, read from the live InputMap so a
## changed binding shows without touching whoever displays it.

const UNBOUND := "unbound"
const SEPARATOR := " / "
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "Mouse Left",
	MOUSE_BUTTON_RIGHT: "Mouse Right",
	MOUSE_BUTTON_MIDDLE: "Mouse Middle",
	MOUSE_BUTTON_WHEEL_UP: "Wheel Up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel Down",
}


## Every event bound to the action, joined; `UNBOUND` for none or for no such action.
static func for_action(action: StringName) -> String:
	if not InputMap.has_action(action):
		return UNBOUND
	var parts: Array[String] = []
	for event in InputMap.action_get_events(action):
		parts.append(for_event(event))
	return SEPARATOR.join(parts) if not parts.is_empty() else UNBOUND


static func for_event(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		var keycode := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return OS.get_keycode_string(keycode)
	if event is InputEventMouseButton:
		var button := (event as InputEventMouseButton).button_index
		return MOUSE_NAMES.get(button, "Mouse %d" % button)
	if event is InputEventJoypadButton:
		return "Pad %d" % (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		return "Pad axis %d%s" % [motion.axis, "+" if motion.axis_value >= 0.0 else "-"]
	return event.as_text()
