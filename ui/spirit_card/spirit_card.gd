class_name SpiritCard
extends PanelContainer
## The card a selected spirit docks at the left edge: its state, its bond and how far to the next
## tier, its lustres while summoned, and the gifts, with what it is known to think of each. An
## outline's card gives only its hint. It reads the circle and gives nothing; the realm does.
## https://github.com/snackpackgames/cosmicparade/issues/277

signal give_requested(gift: Gift)
signal closed

const DOCK := Vector2(16, 60)
const WIDTH := 350.0
const OUTLINE_TITLE := "An outline at the realm's edge"
const GIFTED := "Gifted this parade ✓"
const MARKS := {
	SpiritRecord.Taste.LOVED: "♥ ",
	SpiritRecord.Taste.LIKED: "♡ ",
	SpiritRecord.Taste.NEUTRAL: "· ",
}
const WORDS := {
	SpiritRecord.Taste.LOVED: "Loved",
	SpiritRecord.Taste.LIKED: "Liked",
	SpiritRecord.Taste.NEUTRAL: "Neutral",
}
const UNKNOWN_MARK := "?  "
const UNKNOWN_WORD := "???"

## False where the card sits inside another screen, which owns cancel.
var closes_on_cancel := true

var _layout := VBoxContainer.new()
var _give_buttons: Dictionary[Gift, Button] = {}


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


func show_record(
	record: SpiritRecord,
	circle: SpiritCircle,
	stock: SpiritStock,
	roster: SpiritRoster,
	with_gifts: bool = true,
) -> void:
	_clear()
	var tier := circle.tier_of(record)
	_label(record.definition.spirit_name)
	_label(_state_text(record))
	_label("Bond  %s" % SpiritRules.ROMAN[tier])
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.value = circle.progress_of(record)
	_layout.add_child(bar)
	if circle.is_at_top_tier(record):
		_label("Highest tier reached")
	else:
		_label("%d%% of the way to tier %s" % [
			int(circle.progress_of(record) * 100.0), SpiritRules.ROMAN[tier + 1]
		])
	if record.state == SpiritRecord.State.SUMMONED:
		_label("✦ Lustres this parade: %d of %d (at the Altar)" % [
			circle.lustres_left(record), tier
		])
	if with_gifts:
		_gifts(record, circle, stock, roster)
	_open()


func show_outline(hint: String) -> void:
	_clear()
	_label(OUTLINE_TITLE)
	var text := _label(hint)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_open()


func close() -> void:
	if not visible:
		return
	_clear()
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Every label's text, in order.
func lines() -> PackedStringArray:
	var result := PackedStringArray()
	_collect_lines(_layout, result)
	return result


func give_button(gift: Gift) -> Button:
	return _give_buttons.get(gift)


func _input(event: InputEvent) -> void:
	if not visible or not closes_on_cancel:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("realm_cancel"):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		close()


func _state_text(record: SpiritRecord) -> String:
	match record.state:
		SpiritRecord.State.VISITING:
			return "Visiting"
		SpiritRecord.State.SUMMONED:
			if record.summon_left == 1:
				return "Summoned · 1 parade left"
			return "Summoned · %d parades left" % record.summon_left
	return "Away"


func _gifts(
	record: SpiritRecord, circle: SpiritCircle, stock: SpiritStock, roster: SpiritRoster
) -> void:
	_label("Gifts")
	for gift in roster.gifts:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_layout.add_child(row)
		var known: bool = record.discovered.get(gift, false)
		var taste := record.taste_of(gift)
		var name_label := _label((MARKS[taste] if known else UNKNOWN_MARK) + gift.gift_name, row)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(WORDS[taste] if known else UNKNOWN_WORD, row)
		var button := Button.new()
		button.text = "Give (%d)" % stock.gifts(gift)
		var refusal := circle.gift_refusal(record, gift)
		button.disabled = refusal != ""
		button.tooltip_text = refusal
		button.pressed.connect(_request_gift.bind(gift))
		row.add_child(button)
		_give_buttons[gift] = button
	if record.gifted_this_parade:
		_label(GIFTED)


func _request_gift(gift: Gift) -> void:
	give_requested.emit(gift)


func _label(text: String, parent: Control = _layout) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label


func _open() -> void:
	visible = true
	for button: Button in _give_buttons.values():
		if not button.disabled:
			button.grab_focus()
			return


func _collect_lines(node: Node, into: PackedStringArray) -> void:
	for child in node.get_children():
		if child is Label:
			into.append((child as Label).text)
		else:
			_collect_lines(child, into)


func _clear() -> void:
	_give_buttons.clear()
	for child in _layout.get_children():
		_layout.remove_child(child)
		child.queue_free()
