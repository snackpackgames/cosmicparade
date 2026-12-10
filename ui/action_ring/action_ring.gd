class_name ActionRing
extends Control
## A ring of verbs laid on a circle around a screen point. Every entry is a focusable button, so it
## works by pointer, keyboard and controller. Nothing is hidden: an unavailable verb shows disabled
## with its reason, which is also shown under the ring while it has focus. A caption, when given,
## reads above the ring: what the piece holds, say.
## https://github.com/snackpackgames/cosmicparade/issues/239
## https://github.com/snackpackgames/cosmicparade/issues/275

signal chosen(action: StringName)
signal closed

const RADIUS := 90.0
const BUTTON_SIZE := Vector2(96, 36)
const CAPTION_SIZE := Vector2(280, 24)

var _buttons: Array[Button] = []
var _entries: Array[ActionRingEntry] = []
var _reason := Label.new()
var _caption := Label.new()
var _centre := Vector2.ZERO


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reason)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.visible = false
	add_child(_caption)


func open(at: Vector2, entries: Array[ActionRingEntry], caption_text: String = "") -> void:
	_clear()
	_entries = entries
	_centre = at
	_caption.text = caption_text
	_caption.visible = caption_text != ""
	_caption.size = CAPTION_SIZE
	_caption.position = at - Vector2(CAPTION_SIZE.x / 2.0, RADIUS + BUTTON_SIZE.y + CAPTION_SIZE.y)
	var count := entries.size()
	for i in count:
		var entry := entries[i]
		var angle := TAU * i / count - PI / 2.0
		var button := Button.new()
		button.text = entry.label
		button.custom_minimum_size = BUTTON_SIZE
		button.size = BUTTON_SIZE
		button.position = at + Vector2.from_angle(angle) * RADIUS - BUTTON_SIZE / 2.0
		button.disabled = entry.refusal != ""
		button.tooltip_text = entry.refusal
		button.focus_entered.connect(_show_reason.bind(entry))
		button.pressed.connect(_choose.bind(entry.action))
		add_child(button)
		_buttons.append(button)
	visible = true
	for i in count:
		if entries[i].refusal == "":
			_buttons[i].grab_focus()
			break


func close() -> void:
	if not visible:
		return
	_clear()
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func caption() -> String:
	return _caption.text


func caption_label() -> Label:
	return _caption


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("realm_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		close()


func _choose(action: StringName) -> void:
	_clear()
	visible = false
	chosen.emit(action)


func _show_reason(entry: ActionRingEntry) -> void:
	_reason.text = entry.refusal
	_reason.size = Vector2(240, 24)
	_reason.position = _centre + Vector2(-120, RADIUS + BUTTON_SIZE.y)


func _clear() -> void:
	for button in _buttons:
		remove_child(button)
		button.queue_free()
	_buttons.clear()
	_entries = []
	_reason.text = ""
	_caption.text = ""
	_caption.visible = false
