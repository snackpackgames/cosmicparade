class_name AwayCard
extends PanelContainer
## The "While you were away" card the realm opens on coming home: the rewards on one line, then
## what the parade changed. A line about a spirit that is present selects it. It gives nothing but
## `spirit_chosen`; the realm acts on it.
## https://github.com/snackpackgames/cosmicparade/issues/359

signal spirit_chosen(record: SpiritRecord)

const DOCK := Vector2(16, 240)
const WIDTH := 350.0

var _layout := VBoxContainer.new()
var _lines: Array[String] = []


func _ready() -> void:
	visible = false
	position = DOCK
	custom_minimum_size.x = WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.14, 0.95)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel", style)
	_layout.add_theme_constant_override("separation", 8)
	add_child(_layout)


func open(rewards: String, report: ParadeReport) -> void:
	_clear()
	var title := Label.new()
	title.text = "While you were away"
	_layout.add_child(title)
	_line(rewards, null)
	for record in report.met:
		_line("%s came to visit for the first time" % record.definition.spirit_name, record)
	for record in report.returned:
		_line("%s came back" % record.definition.spirit_name, record)
	for record in report.departed:
		var text := "%s left, and left a %s seed" % [
			record.definition.spirit_name, record.definition.parting_seed.fruit_name,
		]
		_line(text, record)
	for record in report.summons_ended:
		var ending := "it stayed to visit" if record.is_present() else "it went away"
		_line("%s's summon ended, and %s" % [record.definition.spirit_name, ending], record)
	for _piece in report.lapsed:
		_line("An offering ran out at a shrine", null)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	_layout.add_child(close_button)
	visible = true


func close() -> void:
	_clear()
	visible = false


func is_open() -> bool:
	return visible


## Every line's text, in order.
func lines() -> Array[String]:
	return _lines


func _line(text: String, record: SpiritRecord) -> void:
	_lines.append(text)
	if record != null and record.is_present():
		var button := Button.new()
		button.text = text
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(spirit_chosen.emit.bind(record))
		_layout.add_child(button)
		return
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_layout.add_child(label)


func _clear() -> void:
	_lines.clear()
	for child in _layout.get_children():
		_layout.remove_child(child)
		child.queue_free()
