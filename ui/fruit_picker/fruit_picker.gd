class_name FruitPicker
extends Control
## The fruit a shrine can be offered: one row per fruit with what is in stock, opened from the
## shrine's Offer verb. It reads the stock and takes nothing; the realm makes the offering.
## https://github.com/snackpackgames/cosmicparade/issues/275

signal chosen(fruit: Fruit)
signal closed

const TITLE := "Offer to the shrine"
const NONE_IN_STOCK := "None in stock"

var _title := Label.new()
var _rows := VBoxContainer.new()
var _row_for: Dictionary[Fruit, Button] = {}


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


func open(stock: FruitStock, fruits: Array[Fruit]) -> void:
	_clear()
	for fruit in fruits:
		var button := Button.new()
		button.text = _row_text(stock, fruit)
		button.disabled = not stock.can_offer(fruit)
		button.tooltip_text = NONE_IN_STOCK if button.disabled else ""
		button.pressed.connect(_choose.bind(fruit))
		_rows.add_child(button)
		_row_for[fruit] = button
	visible = true
	for fruit in fruits:
		if not _row_for[fruit].disabled:
			_row_for[fruit].grab_focus()
			break


func close() -> void:
	if not visible:
		return
	_clear()
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func title() -> String:
	return _title.text


func row_for(fruit: Fruit) -> Button:
	return _row_for.get(fruit)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("realm_cancel"):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		close()


func _choose(fruit: Fruit) -> void:
	_clear()
	visible = false
	chosen.emit(fruit)


func _row_text(stock: FruitStock, fruit: Fruit) -> String:
	var text := "%s ×%d" % [fruit.fruit_name, stock.whole(fruit)]
	if stock.spare(fruit) > 0:
		text += " · +%d parades" % stock.spare(fruit)
	return text


func _clear() -> void:
	for button: Button in _row_for.values():
		_rows.remove_child(button)
		button.queue_free()
	_row_for.clear()
