class_name SailPanel
extends Control
## The panel that sets sail: one line per travelling bag, and a Set sail button, or the reason there
## is none. Opened from the moored ship, its ring's Parade entry or the HUD's Parade button. It
## reads the bags it is given and sends nothing; the realm departs on `set_sail`.
## https://github.com/snackpackgames/cosmicparade/issues/372

signal set_sail
signal closed

const TITLE := "Set sail"
const BAG_LINE := "%s · %d tiles"
const PICK_HINT := "You'll pick one when you land."
const BUTTON_TEXT := "Set sail"
const REFUSAL := "No bag is ready to travel. Mark a valid bag in your bags."

var _title := Label.new()
var _rows := VBoxContainer.new()
var _hint := Label.new()
var _message := Label.new()
var _button := Button.new()
var _refusal := ""


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.7)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.14, 0.98)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	_title.text = TITLE
	layout.add_child(_title)
	_rows.add_theme_constant_override("separation", 6)
	layout.add_child(_rows)
	_hint.text = PICK_HINT
	layout.add_child(_hint)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size.x = 320.0
	layout.add_child(_message)
	_button.text = BUTTON_TEXT
	_button.pressed.connect(_on_button_pressed)
	layout.add_child(_button)


## Lists `bags`, or says why there is nothing to sail with. Read afresh on every open.
func open(bags: Array[BagSnapshot]) -> void:
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	for bag in bags:
		var line := Label.new()
		line.text = BAG_LINE % [bag.bag_name, bag.tiles.size()]
		_rows.add_child(line)
	_refusal = "" if not bags.is_empty() else REFUSAL
	_message.text = _refusal
	_message.visible = _refusal != ""
	_hint.visible = _refusal == ""
	_button.disabled = _refusal != ""
	visible = true
	if not _button.disabled:
		_button.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Why Set sail is disabled, or "" when it is not.
func refusal() -> String:
	return _refusal


func title() -> String:
	return _title.text


## The bag lines, in order.
func lines() -> Array[String]:
	var result: Array[String] = []
	for row: Label in _rows.get_children():
		if not row.is_queued_for_deletion():
			result.append(row.text)
	return result


func button() -> Button:
	return _button


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("realm_cancel"):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		close()


func _on_button_pressed() -> void:
	if _refusal != "" or not visible:
		return
	close()
	set_sail.emit()
