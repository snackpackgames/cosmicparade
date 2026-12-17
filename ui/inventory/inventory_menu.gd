class_name InventoryMenu
extends Control
## The Inventory's full menu: a modal over the board with a tab per store. Only the Storeroom tab
## is built; the Cabinet and Pantry tabs are shown dimmed as later. The Storeroom tab is a grid of
## cards, one per entry with its count, and a detail pane for the selected entry with its footprint,
## its placement criteria and a Lift button. An entry the realm would refuse stays listed, dimmed
## and still selectable so its detail can be read; only its Lift button is disabled.
##
## It reads the Storeroom and takes nothing: Lift asks, and the realm lifts. The refusal and
## standing text come from the realm as callables, so the menu never asks what a piece is.
## https://github.com/snackpackgames/cosmicparade/issues/328
## https://github.com/snackpackgames/cosmicparade/issues/334

signal lift_requested(definition: PieceDefinition)
signal closed
## Asks to pin the Inventory as a tray (`&"tray"`) or a drawer (`&"drawer"`).
signal pin_requested(kind: StringName)

const TABS := ["Storeroom", "Cabinet · later", "Pantry · later"]
const LIFT := "Lift"
const DIMMED := 0.45
const PIN_TRAY := "Pin as tray"
const PIN_DRAWER := "Pin as drawer"
const COLUMNS := 4
const CARD_SIZE := Vector2(150, 72)

var _storeroom: Storeroom
var _refusal: Callable
var _standing: Callable
var _selected: PieceDefinition
var _card_for: Dictionary[PieceDefinition, Button] = {}
var _cards := ButtonGroup.new()
var _tab_buttons: Array[Button] = []
var _pin_tray := Button.new()
var _pin_drawer := Button.new()
var _grid := GridContainer.new()
var _glyph := FootprintGlyph.new()
var _lines := VBoxContainer.new()
var _lift := Button.new()


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.6)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _panel(Color(0.13, 0.11, 0.2), 12))
	centre.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)
	column.add_child(_tab_row())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body.add_child(_grid)
	body.add_child(_detail_pane())


func open(storeroom: Storeroom, refusal: Callable, standing: Callable) -> void:
	_storeroom = storeroom
	_refusal = refusal
	_standing = standing
	if not _storeroom.changed.is_connected(refresh):
		_storeroom.changed.connect(refresh)
	var entries := _storeroom.entries()
	_selected = entries[0] if not entries.is_empty() else null
	refresh()
	visible = true
	if _selected != null:
		_card_for[_selected].grab_focus()


func close() -> void:
	if not visible:
		return
	if _storeroom != null and _storeroom.changed.is_connected(refresh):
		_storeroom.changed.disconnect(refresh)
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Rewrites every card and the detail pane from the Storeroom as it stands now. Entries are only
## ever appended to the Storeroom, so a card is added for a new one and never removed.
func refresh() -> void:
	if _storeroom == null:
		return
	for definition in _storeroom.entries():
		if not _card_for.has(definition):
			_add_card(definition)
		var card := _card_for[definition]
		var refusal := _refusal_for(definition)
		card.text = "%s ×%d" % [definition.piece_name, _storeroom.count(definition)]
		if refusal != "":
			card.text += "\n" + refusal
		card.modulate.a = DIMMED if refusal != "" else 1.0
	_show_detail()


func card_for(definition: PieceDefinition) -> Button:
	return _card_for.get(definition)


func select(definition: PieceDefinition) -> void:
	_selected = definition
	_show_detail()


func lift_button() -> Button:
	return _lift


## The detail pane's text, top to bottom: the name, each placement criterion, the standing text if
## there is one, then the refusal if there is one.
func detail_lines() -> Array[String]:
	var lines: Array[String] = []
	if _selected == null:
		return lines
	lines.append(_selected.piece_name)
	lines.append_array(criteria_lines(_selected))
	var standing: String = _standing.call(_selected)
	if standing != "":
		lines.append(standing)
	var refusal := _refusal_for(_selected)
	if refusal != "":
		lines.append(refusal)
	return lines


## Each placement criterion of `definition`, as the player reads it. The tray and drawer list
## them the same way.
static func criteria_lines(definition: PieceDefinition) -> Array[String]:
	var lines: Array[String] = []
	if definition.carriable != null:
		for criterion in definition.carriable.criteria:
			lines.append(criterion.describe())
	return lines


func tab_buttons() -> Array[Button]:
	return _tab_buttons.duplicate()


func pin_tray_button() -> Button:
	return _pin_tray


func pin_drawer_button() -> Button:
	return _pin_drawer


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if (
		event.is_action_pressed("ui_cancel")
		or event.is_action_pressed("realm_cancel")
		or event.is_action_pressed("realm_inventory")
	):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		close()


func _tab_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	for i in TABS.size():
		var tab := Button.new()
		tab.text = TABS[i]
		tab.toggle_mode = true
		tab.button_pressed = i == 0
		tab.disabled = i != 0
		tab.focus_mode = Control.FOCUS_NONE
		row.add_child(tab)
		_tab_buttons.append(tab)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	for pair in [[_pin_tray, PIN_TRAY, &"tray"], [_pin_drawer, PIN_DRAWER, &"drawer"]]:
		var pin_button: Button = pair[0]
		pin_button.text = pair[1]
		pin_button.focus_mode = Control.FOCUS_NONE
		pin_button.pressed.connect(pin_requested.emit.bind(pair[2]))
		row.add_child(pin_button)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	row.add_child(close_button)
	return row


func _detail_pane() -> PanelContainer:
	var pane := PanelContainer.new()
	pane.add_theme_stylebox_override("panel", _panel(Color(0.09, 0.08, 0.15), 8))
	pane.custom_minimum_size = Vector2(280, 320)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	pane.add_child(column)
	_glyph.custom_minimum_size = Vector2(240, 120)
	column.add_child(_glyph)
	_lines.add_theme_constant_override("separation", 4)
	column.add_child(_lines)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	_lift.text = LIFT
	_lift.custom_minimum_size = Vector2(0, 44)
	_lift.pressed.connect(_on_lift_pressed)
	column.add_child(_lift)
	return pane


func _add_card(definition: PieceDefinition) -> void:
	var card := Button.new()
	card.toggle_mode = true
	card.button_group = _cards
	card.custom_minimum_size = CARD_SIZE
	card.pressed.connect(select.bind(definition))
	_grid.add_child(card)
	_card_for[definition] = card


func _show_detail() -> void:
	for line in _lines.get_children():
		_lines.remove_child(line)
		line.queue_free()
	if _selected == null:
		_lift.disabled = true
		return
	if _card_for.has(_selected):
		_card_for[_selected].set_pressed_no_signal(true)
	_glyph.show_piece(_selected)
	for text in detail_lines():
		var label := Label.new()
		label.text = text
		_lines.add_child(label)
	var refusal := _refusal_for(_selected)
	_lift.disabled = refusal != ""
	_lift.tooltip_text = refusal


func _on_lift_pressed() -> void:
	if _selected == null or _refusal_for(_selected) != "":
		return
	lift_requested.emit(_selected)


func _refusal_for(definition: PieceDefinition) -> String:
	return _refusal.call(definition)


func _panel(colour: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(12)
	return style
