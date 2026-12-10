class_name SpiritRosterScreen
extends Control
## Every spirit in the roster, met or not, opened from a realm hotkey or the HUD. A met spirit's
## detail is its card, with Give only while it is present, then what it comes for, its lustres,
## its boon and how to summon it. An unmet spirit is a silhouette, or an outline's hint. It reads
## the circle and gives nothing; the realm does.
## https://github.com/snackpackgames/cosmicparade/issues/279

signal closed
signal give_requested(record: SpiritRecord, gift: Gift)

const CARD_SCENE := preload("res://ui/spirit_card/spirit_card.tscn")
const NOT_MET := "Not yet met"
const WAITING := "? · Waiting at a shrine"
const SUMMON_NOTE := "Summon at the Altar · 1 arrangement"

var _circle: SpiritCircle
var _stock: SpiritStock
var _roster: SpiritRoster
var _hints: Dictionary = {}
var _selected: SpiritRecord
var _counter := Label.new()
var _rows := VBoxContainer.new()
var _row_buttons: Dictionary[SpiritRecord, Button] = {}
var _card: SpiritCard
var _extras := VBoxContainer.new()
var _message := Label.new()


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
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	panel.add_child(columns)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 260
	list.add_child(_counter)
	_rows.add_theme_constant_override("separation", 6)
	list.add_child(_rows)
	columns.add_child(list)
	var detail := VBoxContainer.new()
	detail.custom_minimum_size.x = 380
	detail.add_theme_constant_override("separation", 10)
	_card = CARD_SCENE.instantiate()
	_card.closes_on_cancel = false
	_card.give_requested.connect(_on_give_requested)
	detail.add_child(_card)
	_extras.add_theme_constant_override("separation", 6)
	detail.add_child(_extras)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(_message)
	columns.add_child(detail)


## `hints` maps an outline's record to its hint.
func open(
	circle: SpiritCircle, stock: SpiritStock, roster: SpiritRoster, hints: Dictionary
) -> void:
	_circle = circle
	_stock = stock
	_roster = roster
	_hints = hints
	visible = true
	select(_selected if _selected in circle.records else circle.records[0])
	_row_buttons[_selected].grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Shows the spirit's detail, and reads every row again from the circle.
func select(record: SpiritRecord) -> void:
	_selected = record
	_rebuild_rows()
	_clear(_extras)
	_message.visible = not record.is_met()
	if not record.is_met():
		_card.close()
		_message.text = _hints.get(record, NOT_MET)
		return
	_card.show_record(record, _circle, _stock, _roster, record.is_present())
	_line("Comes for: %s" % record.definition.attraction.describe())
	_line("Lustres")
	var list := _roster.lustre_list_for(record.definition)
	for lustre in list.lustres if list != null else []:
		var text := "%s  %s" % [SpiritRules.ROMAN[lustre.tier], lustre.lustre_name]
		if lustre.tier > _circle.tier_of(record):
			text += " · locked"
		_line(text)
	_line("Boon: projects %s" % Domain.Kind.keys()[record.definition.domain].capitalize())
	_line(SUMMON_NOTE)


func row_text(record: SpiritRecord) -> String:
	if record.is_met():
		return "%s · %s · %s" % [
			record.definition.spirit_name,
			record.state_word(),
			SpiritRules.ROMAN[_circle.tier_of(record)],
		]
	if record.outline_shrine != null:
		return WAITING
	return "?"


func counter_text() -> String:
	return "%d of %d met" % [_circle.met_count(), _circle.records.size()]


## The selected spirit's detail, every line in order.
func detail_lines() -> PackedStringArray:
	if _message.visible:
		return PackedStringArray([_message.text])
	var result := _card.lines()
	for child in _extras.get_children():
		result.append((child as Label).text)
	return result


## The selected spirit's Give button for the gift, while it is present.
func give_button(gift: Gift) -> Button:
	return _card.give_button(gift) if _card.is_open() else null


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("realm_cancel"):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		close()


func _rebuild_rows() -> void:
	_counter.text = counter_text()
	_clear(_rows)
	_row_buttons.clear()
	for record in _circle.records:
		var button := Button.new()
		button.text = row_text(record)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.set_pressed_no_signal(record == _selected)
		button.pressed.connect(select.bind(record))
		_rows.add_child(button)
		_row_buttons[record] = button


func _on_give_requested(gift: Gift) -> void:
	give_requested.emit(_selected, gift)


func _line(text: String) -> void:
	var label := Label.new()
	label.text = text
	_extras.add_child(label)


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
