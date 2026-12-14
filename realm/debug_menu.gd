class_name DebugMenu
extends CanvasLayer
## DEBUG ONLY. The realm's debug menu: a panel on the left edge, below `RequirementList`, holding
## the three readouts, a button per debug action and every control, each with its live binding.
## It collapses to a tab from its header button or the `debug_toggle_menu` key. It sits on canvas
## layer 0, under the HUD (layer 1), so the player's screens draw over it and take the clicks. It
## only asks for actions: the realm decides what they do (`RealmDebugActions`).

## A button asks the realm to run its debug action.
signal debug_action_requested(action: StringName)

## Clears `RequirementList`, which sits at the top left down to y 216.
const PANEL_TOP := 232.0
const PANEL_WIDTH := 380.0
const PANEL_MARGIN := 16.0
const CURSOR_TOOLTIP := "Acts on the last hex you aimed at before moving onto this menu."
const EXPANDED_TEXT := "◂ Debug"
const COLLAPSED_TEXT := "▸"
## Control groups by action prefix, in display order. Anything else is listed under "Other".
const CONTROL_GROUPS := {"realm_": "Realm", "camera_": "Camera", "bag_": "Bag"}
const OTHER_GROUP := "Other"

var _collapsed := false
var _buttons: Dictionary = {}

@onready var readout: DebugReadout = %DebugReadout
@onready var meld: MeldReadout = %MeldReadout
@onready var terrain: TerrainReadout = %TerrainReadout
@onready var _panel: PanelContainer = %Panel
@onready var _body: Control = %Body
@onready var _collapse_button: Button = %CollapseButton
@onready var _actions: VBoxContainer = %Actions
@onready var _controls: Label = %Controls


func _ready() -> void:
	_collapse_button.pressed.connect(_on_collapse_pressed)
	_place_panel()
	refresh_bindings()


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed(&"debug_toggle_menu"):
		set_collapsed(not _collapsed)
		get_viewport().set_input_as_handled()


## One button per action, in the order given. Cursor-targeted ones say which hex they act on.
func show_debug_actions(actions: Array[StringName], cursor_targeted: Array[StringName]) -> void:
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	_buttons.clear()
	for action in actions:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = CURSOR_TOOLTIP if cursor_targeted.has(action) else ""
		button.pressed.connect(_on_action_pressed.bind(action))
		_actions.add_child(button)
		_buttons[action] = button
	_refresh_button_texts()


func action_button(action: StringName) -> Button:
	return _buttons.get(action)


## Every game control, grouped, one line each: its name and its bindings.
func controls_text() -> String:
	var groups := {}
	for action: StringName in InputMap.get_actions():
		var name := String(action)
		if name.begins_with("debug_") or name.begins_with("ui_"):
			continue
		var group := OTHER_GROUP
		var label := name
		for prefix: String in CONTROL_GROUPS:
			if name.begins_with(prefix):
				group = CONTROL_GROUPS[prefix]
				label = name.trim_prefix(prefix)
		if not groups.has(group):
			groups[group] = [] as Array[String]
		groups[group].append("  %s  %s" % [_humanise(label), BindingText.for_action(action)])
	var lines: Array[String] = []
	for group: String in CONTROL_GROUPS.values() + [OTHER_GROUP]:
		if groups.has(group):
			lines.append(group)
			lines.append_array(groups[group])
	return "\n".join(lines)


## Re-reads every binding, so a rebind shows the next time the menu opens.
func refresh_bindings() -> void:
	_refresh_button_texts()
	_controls.text = controls_text()


func set_collapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	_body.visible = not collapsed
	_collapse_button.text = COLLAPSED_TEXT if collapsed else EXPANDED_TEXT
	_place_panel()
	if not collapsed:
		refresh_bindings()


func is_collapsed() -> bool:
	return _collapsed


func _on_collapse_pressed() -> void:
	set_collapsed(not _collapsed)


func _on_action_pressed(action: StringName) -> void:
	debug_action_requested.emit(action)


func _refresh_button_texts() -> void:
	for action: StringName in _buttons:
		var label := _humanise(String(action).trim_prefix("debug_"))
		_buttons[action].text = "%s  [%s]" % [label, BindingText.for_action(action)]


# Expanded: a column from below the requirement list to the bottom margin. Collapsed: only as
# big as the tab button, at the same top.
func _place_panel() -> void:
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.offset_left = 0.0
	_panel.offset_top = PANEL_TOP
	if _collapsed:
		_panel.anchor_bottom = 0.0
		_panel.offset_right = 0.0
		_panel.offset_bottom = PANEL_TOP
	else:
		_panel.anchor_bottom = 1.0
		_panel.offset_right = PANEL_WIDTH
		_panel.offset_bottom = -PANEL_MARGIN


static func _humanise(snake: String) -> String:
	var words := snake.replace("_", " ")
	return words.left(1).to_upper() + words.substr(1)
