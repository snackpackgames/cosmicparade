class_name BagRail
extends VBoxContainer
## The open bag's left rail: the way back to the boxes, and every bag with its status and travel
## mark, the open one highlighted.
## https://github.com/snackpackgames/cosmicparade/issues/244

signal back_requested
signal selected(bag: Bag)

var _cabinet: Cabinet
var _current: Bag
var _checks: Dictionary[Bag, CheckBox] = {}


func configure(cabinet: Cabinet, current: Bag) -> void:
	_cabinet = cabinet
	_current = current
	custom_minimum_size = Vector2(190, 0)
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_checks.clear()
	var back := Button.new()
	back.text = "← All bags"
	back.pressed.connect(back_requested.emit)
	add_child(back)
	CabinetStyle.label(
		self,
		"Travelling %d/%d" % [cabinet.travelling_count(), cabinet.rules.shortlist],
		12, CabinetStyle.MUTED
	)
	for bag in cabinet.bags:
		_card(bag)


## Opens the bag `step` places along, wrapping at either end.
func select_next(step: int) -> void:
	var bags := _cabinet.bags
	if bags.is_empty():
		return
	var index := maxi(bags.find(_current), 0)
	selected.emit(bags[posmod(index + step, bags.size())])


func travel_check(bag: Bag) -> CheckBox:
	return _checks.get(bag)


func _card(bag: Bag) -> void:
	var bag_status := _cabinet.status(bag)
	var card := CabinetStyle.panel(
		Color(0.24, 0.22, 0.3) if bag == _current else Color(0.17, 0.17, 0.22), 6
	)
	add_child(card)
	var inner := VBoxContainer.new()
	card.add_child(inner)
	var pick := Button.new()
	pick.text = bag.bag_name
	pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pick.clip_text = true
	pick.pressed.connect(selected.emit.bind(bag))
	inner.add_child(pick)
	var line := HBoxContainer.new()
	inner.add_child(line)
	CabinetStyle.label(line, "%d  " % bag_status.owned, 12, CabinetStyle.MUTED)
	CabinetStyle.state_label(line, bag_status, 12)
	var refusal := _cabinet.travel_refusal(bag)
	var travels := CheckBox.new()
	travels.text = "Travels"
	travels.set_pressed_no_signal(bag.travelling)
	travels.disabled = not bag.travelling and not refusal.is_empty()
	travels.tooltip_text = "" if bag.travelling else refusal
	travels.toggled.connect(_on_travels_toggled.bind(bag))
	inner.add_child(travels)
	_checks[bag] = travels


func _on_travels_toggled(on: bool, bag: Bag) -> void:
	if on:
		_cabinet.mark_travel(bag)
	else:
		_cabinet.unmark_travel(bag)
