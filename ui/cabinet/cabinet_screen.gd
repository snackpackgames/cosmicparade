class_name CabinetScreen
extends Control
## The cabinet and its bags, opened from the Mooring's ring. The Bags tab shows each bag as a box,
## the Cabinet tab shows the tiles as shelves, and opening a bag edits it. It redraws whenever the
## cabinet changes, and calls only the cabinet.
## https://github.com/snackpackgames/cosmicparade/issues/244

signal closed

const PAGE_LABELS := {&"bags": "Bags", &"cabinet": "Cabinet"}
const FILTER_LABELS := {&"all": "All", &"lustred": "Lustred"}

## `&"bags"`, `&"cabinet"`, or `&"bag"` while a bag is open.
var page: StringName = &"bags"

var _cabinet: Cabinet
var _roster: TileRoster
var _bag: Bag
var _filter: StringName = &"all"
var _rebuilding := false
var _stale := false
var _page_buttons: Dictionary[StringName, Button] = {}
var _chips: Dictionary[StringName, Button] = {}
var _body := VBoxContainer.new()
var _boxes: BagBoxes
var _shelves: CabinetShelves
var _rail: BagRail
var _contents: BagContents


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
	var panel := CabinetStyle.panel(Color(0.11, 0.11, 0.16, 0.98), 14)
	panel.custom_minimum_size = Vector2(1240, 820)
	centre.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	for each: StringName in PAGE_LABELS:
		var button := Button.new()
		button.text = "  %s  " % PAGE_LABELS[each]
		button.toggle_mode = true
		button.pressed.connect(show_page.bind(each))
		header.add_child(button)
		_page_buttons[each] = button
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_body)


func open(cabinet: Cabinet, roster: TileRoster) -> void:
	_cabinet = cabinet
	_roster = roster
	if not _cabinet.changed.is_connected(_rebuild):
		_cabinet.changed.connect(_rebuild)
	visible = true
	show_page(&"bags")


func close() -> void:
	if not visible:
		return
	visible = false
	if _cabinet.changed.is_connected(_rebuild):
		_cabinet.changed.disconnect(_rebuild)
	_clear_body()
	closed.emit()


func is_open() -> bool:
	return visible


func show_page(new_page: StringName) -> void:
	page = new_page
	_rebuild()


func open_bag(bag: Bag) -> void:
	_bag = bag
	show_page(&"bag")


## The bag the editor has open, or null.
func opened_bag() -> Bag:
	return _bag if page == &"bag" else null


## The open bag's rail, while a bag is open; null otherwise.
func bag_rail() -> BagRail:
	return _rail


## The open bag's contents panel, while a bag is open; null otherwise.
func bag_contents() -> BagContents:
	return _contents


## Fades the stacks the filter does not match. Nothing is redrawn, so the shelves keep their scroll.
func set_filter(filter: StringName) -> void:
	_filter = filter
	for each: StringName in _chips:
		_chips[each].set_pressed_no_signal(each == filter)
	if _shelves != null:
		_shelves.filter = filter


## The Bags tab's boxes, while it shows; null otherwise.
func bag_boxes() -> BagBoxes:
	return _boxes


## The shelves, on the Cabinet tab or in the open bag; null otherwise.
func shelves() -> CabinetShelves:
	return _shelves


func _input(event: InputEvent) -> void:
	if not visible or (_contents != null and _contents.confirm_dialog().visible):
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("realm_cancel"):
		_handled()
		close()
	elif page != &"bag":
		return
	elif event.is_action_pressed("bag_prev"):
		_handled()
		_rail.select_next(-1)
	elif event.is_action_pressed("bag_next"):
		_handled()
		_rail.select_next(1)
	elif event.is_action_pressed("bag_travel"):
		_handled()
		_toggle_travel(_bag)
	elif event.is_action_pressed("bag_remove"):
		_handled()
		_remove_focused()


func _handled() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _toggle_travel(bag: Bag) -> void:
	if bag.travelling:
		_cabinet.unmark_travel(bag)
	else:
		_cabinet.mark_travel(bag)


# Takes a copy of the focused shelf stack out of the open bag, if the bag lists it.
func _remove_focused() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var tile: Tile = _shelves.tile_of(focused) if focused != null else null
	if tile != null and _bag.listed_of(tile) > 0:
		_cabinet.remove_from_bag(_bag, tile)


# Redraws the page from the cabinet as it stands. A change made while drawing, such as a name
# field committing as it leaves the tree, redraws once more afterwards.
func _rebuild() -> void:
	if not visible:
		return
	if _rebuilding:
		_stale = true
		return
	_rebuilding = true
	var focus_key: Variant = _focus_key()
	if page == &"bag" and not _cabinet.bags.has(_bag):
		page = &"bags"
	if page != &"bag":
		_bag = null
	for each: StringName in _page_buttons:
		_page_buttons[each].set_pressed_no_signal(
			each == page or (page == &"bag" and each == &"bags")
		)
	_clear_body()
	match page:
		&"bags":
			_boxes = BagBoxes.new()
			_body.add_child(_boxes)
			_boxes.configure(_cabinet)
			_boxes.open_requested.connect(open_bag)
		&"cabinet":
			_filter_bar(_body)
			_shelves = _shelves_in(_body)
			_shelves.configure(_cabinet, _roster)
			_shelves.filter = _filter
		&"bag":
			_show_bag()
	_restore_focus(focus_key)
	_rebuilding = false
	if _stale:
		_stale = false
		_rebuild()


func _show_bag() -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	_rail = BagRail.new()
	row.add_child(_rail)
	_rail.configure(_cabinet, _bag)
	_rail.back_requested.connect(show_page.bind(&"bags"))
	_rail.selected.connect(open_bag)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(middle)
	var top := HBoxContainer.new()
	middle.add_child(top)
	CabinetStyle.label(top, "CABINET   ", 13, CabinetStyle.MUTED)
	_filter_bar(top)
	CabinetStyle.label(
		middle, "Click a tile to add a copy. Each tile: in this bag / owned.", 12,
		CabinetStyle.MUTED
	)
	_shelves = _shelves_in(middle)
	_shelves.configure(_cabinet, _roster, _bag)
	_shelves.filter = _filter
	_contents = BagContents.new()
	row.add_child(_contents)
	_contents.configure(_cabinet, _bag)


func _shelves_in(parent: Node) -> CabinetShelves:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var result := CabinetShelves.new()
	scroll.add_child(result)
	return result


func _filter_bar(parent: Node) -> void:
	var bar := HBoxContainer.new()
	parent.add_child(bar)
	_chips.clear()
	for filter in CabinetShelves.filters_for(_roster):
		var chip := Button.new()
		chip.text = FILTER_LABELS.get(filter, String(filter).capitalize())
		chip.toggle_mode = true
		chip.set_pressed_no_signal(filter == _filter)
		chip.pressed.connect(set_filter.bind(filter))
		bar.add_child(chip)
		_chips[filter] = chip


func _clear_body() -> void:
	_boxes = null
	_shelves = null
	_rail = null
	_contents = null
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


# What the focused control stands for, so the same one can take focus after a redraw.
func _focus_key() -> Variant:
	var owner_control := get_viewport().gui_get_focus_owner()
	if owner_control != null and is_ancestor_of(owner_control) \
			and owner_control.has_meta(&"focus_key"):
		return owner_control.get_meta(&"focus_key")
	return null


func _restore_focus(focus_key: Variant) -> void:
	if focus_key == null:
		return
	for child in _body.find_children("*", "Control", true, false):
		if child.has_meta(&"focus_key") and child.get_meta(&"focus_key") == focus_key:
			(child as Control).grab_focus.call_deferred()
			return
