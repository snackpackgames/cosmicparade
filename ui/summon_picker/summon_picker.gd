class_name SummonPicker
extends Control
## The met spirits Summon at the Altar can call: one row per spirit, with its state and bond
## tier and a Summon button the circle may refuse. It reads the circle and summons nothing; the
## realm does.
## https://github.com/snackpackgames/cosmicparade/issues/278

signal chosen(record: SpiritRecord)
signal closed

var _layout := VBoxContainer.new()
var _buttons: Dictionary[SpiritRecord, Button] = {}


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
	_layout.add_theme_constant_override("separation", 10)
	panel.add_child(_layout)


func open(circle: SpiritCircle, stock: SpiritStock) -> void:
	_clear()
	_label("Summon burns 1 flower arrangement · %d held" % stock.arrangements, _layout)
	for record in circle.records:
		if not record.is_met():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_layout.add_child(row)
		var text := _label("%s · %s · Bond %s" % [
			record.definition.spirit_name,
			record.state_word(),
			SpiritRules.ROMAN[circle.tier_of(record)],
		], row)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var button := Button.new()
		button.text = "Summon"
		var refusal := circle.summon_refusal(record)
		button.disabled = refusal != ""
		button.tooltip_text = refusal
		button.pressed.connect(_choose.bind(record))
		row.add_child(button)
		_buttons[record] = button
	visible = true
	for button: Button in _buttons.values():
		if not button.disabled:
			button.grab_focus()
			return


func close() -> void:
	if not visible:
		return
	_clear()
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func summon_button(record: SpiritRecord) -> Button:
	return _buttons.get(record)


## The header, then each row's text, in order.
func lines() -> PackedStringArray:
	var result := PackedStringArray()
	for child in _layout.get_children():
		if child is Label:
			result.append((child as Label).text)
		else:
			for part in child.get_children():
				if part is Label:
					result.append((part as Label).text)
	return result


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("realm_cancel"):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		close()


func _choose(record: SpiritRecord) -> void:
	_clear()
	visible = false
	chosen.emit(record)


func _label(text: String, parent: Control) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label


func _clear() -> void:
	_buttons.clear()
	for child in _layout.get_children():
		_layout.remove_child(child)
		child.queue_free()
