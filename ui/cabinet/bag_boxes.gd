class_name BagBoxes
extends VBoxContainer
## The Bags tab: one box per bag, and a last box that makes a new one.
## https://github.com/snackpackgames/cosmicparade/issues/244

signal open_requested(bag: Bag)

const FAN := 6

var _cabinet: Cabinet
var _boxes: Dictionary[Bag, Control] = {}
var _travel_buttons: Dictionary[Bag, Button] = {}
var _new_box: Control


func configure(cabinet: Cabinet) -> void:
	_cabinet = cabinet
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_boxes.clear()
	_travel_buttons.clear()
	var rules := cabinet.rules
	CabinetStyle.label(
		self,
		"Choose up to %d bags to travel. You pick one on arrival.   Travelling %d/%d" % [
			rules.shortlist, cabinet.travelling_count(), rules.shortlist
		],
		14, CabinetStyle.MUTED
	)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	add_child(grid)
	for bag in cabinet.bags:
		_boxes[bag] = _box(grid, bag)
	_new_box = CabinetStyle.panel(Color(0.14, 0.14, 0.18), 14)
	_new_box.custom_minimum_size = Vector2(260, 270)
	grid.add_child(_new_box)
	var create := Button.new()
	create.text = "+ New bag"
	create.pressed.connect(_on_new_pressed)
	_new_box.add_child(create)


## Every bag's box and the "+ New bag" box.
func box_count() -> int:
	return _boxes.size() + 1


func box_for(bag: Bag) -> Control:
	return _boxes.get(bag)


func travel_button(bag: Bag) -> Button:
	return _travel_buttons.get(bag)


func new_bag_button() -> Button:
	return _new_box.get_child(0)


func _box(grid: Node, bag: Bag) -> Control:
	var bag_status := _cabinet.status(bag)
	var rules := _cabinet.rules
	var card := CabinetStyle.panel(Color(0.2, 0.17, 0.13), 14)
	card.custom_minimum_size = Vector2(260, 270)
	var style: StyleBoxFlat = card.get_theme_stylebox("panel")
	style.set_border_width_all(4 if bag.travelling else 1)
	style.border_color = CabinetStyle.GOLD if bag.travelling else Color(0.4, 0.35, 0.3)
	grid.add_child(card)
	var inner := VBoxContainer.new()
	card.add_child(inner)
	CabinetStyle.label(inner, bag.bag_name, 18)
	var fan := HBoxContainer.new()
	fan.add_theme_constant_override("separation", -10)
	fan.custom_minimum_size = Vector2(0, TileThumbnail.SHELF)
	inner.add_child(fan)
	var entries := bag.entries()
	for i in mini(FAN, entries.size()):
		CabinetStyle.thumbnail(fan, entries[i])
	CabinetStyle.label(
		inner, "%d tiles (%d–%d)" % [bag_status.owned, rules.min_size, rules.max_size], 15
	)
	CabinetStyle.state_label(inner, bag_status)
	var colour: Color = CabinetStyle.STATE_COLOURS[bag_status.state]
	if bag_status.state == BagStatus.State.INVALID:
		CabinetStyle.label(
			inner, "%d more to travel" % (rules.min_size - bag_status.owned), 12, colour
		)
	elif bag_status.state == BagStatus.State.SHORT:
		CabinetStyle.label(
			inner,
			"%d missing, plays with the rest" % (bag_status.listed - bag_status.owned),
			12, colour
		)
	var refusal := _cabinet.travel_refusal(bag)
	var travel := Button.new()
	travel.text = "✈ Travelling" if bag.travelling else "Mark to travel"
	travel.disabled = not bag.travelling and not refusal.is_empty()
	travel.tooltip_text = "" if bag.travelling else refusal
	travel.pressed.connect(toggle_travel.bind(bag))
	inner.add_child(travel)
	_travel_buttons[bag] = travel
	var open := Button.new()
	open.text = "Open"
	open.pressed.connect(open_requested.emit.bind(bag))
	inner.add_child(open)
	return card


## Marks an unmarked bag, or unmarks a marked one, whatever its state: an invalid bag keeps its
## mark until the player takes it off.
func toggle_travel(bag: Bag) -> void:
	if bag.travelling:
		_cabinet.unmark_travel(bag)
	else:
		_cabinet.mark_travel(bag)


func _on_new_pressed() -> void:
	open_requested.emit(_cabinet.new_bag())
