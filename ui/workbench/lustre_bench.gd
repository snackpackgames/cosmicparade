class_name LustreBench
extends HBoxContainer
## The workbench's Lustre tab: the summoned spirits first, then the chosen spirit's lustres, then
## the cabinet's unlustred stacks, and the lustred front a choice would make. Only a summoned
## spirit lustres, up to its bond tier each parade; lustring is otherwise free and moves one copy.
## A spent spirit, and a lustre above its tier, show disabled with their reason.
## https://github.com/snackpackgames/cosmicparade/issues/241
## https://github.com/snackpackgames/cosmicparade/issues/278

const FACE_PREVIEW := preload("res://ui/workbench/face_preview.tscn")

const NONE_SUMMONED := "No summoned spirit. Summon one at the Altar."
const SPENT := "No lustres left this parade"

var kiln: Kiln
var circle: SpiritCircle

var _spirit: SpiritRecord
var _tile: Tile
var _chosen: Lustre
var _stacks := VBoxContainer.new()
var _lustres := VBoxContainer.new()
var _stack_buttons: Dictionary[String, Button] = {}
var _lustre_buttons: Dictionary[Lustre, Button] = {}
var _spirits := VBoxContainer.new()
var _spirit_buttons: Dictionary[SpiritRecord, Button] = {}
var _none_summoned := Label.new()
var _bond := Label.new()
var _empty := Label.new()
var _preview: FacePreview
var _action := Button.new()


func _ready() -> void:
	add_theme_constant_override("separation", 24)
	var spirits_column := VBoxContainer.new()
	var spirits_heading := Label.new()
	spirits_heading.text = "Summoned spirits"
	spirits_column.add_child(spirits_heading)
	_none_summoned.text = NONE_SUMMONED
	spirits_column.add_child(_none_summoned)
	spirits_column.add_child(_spirits)
	add_child(spirits_column)
	var middle := VBoxContainer.new()
	middle.add_child(_bond)
	middle.add_child(_lustres)
	add_child(middle)
	var left := VBoxContainer.new()
	var stacks_heading := Label.new()
	stacks_heading.text = "Cabinet"
	left.add_child(stacks_heading)
	_empty.text = "No unlustred tiles in the cabinet"
	left.add_child(_empty)
	left.add_child(_stacks)
	add_child(left)
	var right := VBoxContainer.new()
	_preview = FACE_PREVIEW.instantiate()
	right.add_child(_preview)
	_action.text = "Lustre"
	_action.pressed.connect(_on_lustre_pressed)
	right.add_child(_action)
	add_child(right)


## `new_circle` may be null, which reads as no spirit summoned.
func setup(new_kiln: Kiln, new_circle: SpiritCircle) -> void:
	kiln = new_kiln
	circle = new_circle
	kiln.cabinet.changed.connect(refresh)
	if circle != null:
		circle.changed.connect(refresh)
	var listed := listed_tiles()
	_tile = listed[0] if not listed.is_empty() else null
	_spirit = _first_ready_spirit()
	_chosen = _first_open_lustre()
	refresh()


func summoned() -> Array[SpiritRecord]:
	if circle == null:
		return []
	return circle.summoned()


## The summoned spirit lustring, as the player chose it.
func select_spirit(record: SpiritRecord) -> void:
	_spirit = record
	if _chosen != null and not _chosen in circle.lustres_of(record):
		_chosen = _first_open_lustre()
	refresh()


func selected_spirit() -> SpiritRecord:
	return _spirit


## The cabinet's stacks with no lustre yet: only those can be lustred.
func listed_tiles() -> Array[Tile]:
	var result: Array[Tile] = []
	for tile in kiln.cabinet.stacks():
		if tile.lustre == null:
			result.append(tile)
	return result


func select(tile: Tile, chosen: Lustre) -> void:
	_tile = tile
	_chosen = chosen
	refresh()


func selected_tile() -> Tile:
	return _tile


## Lustres one copy of the selected stack with the selected spirit, or returns null when the
## spirit or the kiln refuses.
func lustre() -> Tile:
	if _spirit == null or _tile == null or _chosen == null:
		return null
	return circle.lustre(_spirit, kiln, _tile, _chosen)


func stack_button(tile: Tile) -> Button:
	return _stack_buttons.get(tile.key())


func lustre_button(chosen: Lustre) -> Button:
	return _lustre_buttons.get(chosen)


func spirit_button(record: SpiritRecord) -> Button:
	return _spirit_buttons.get(record)


## The tab's standing messages that are showing, such as when no spirit is summoned.
func notices() -> PackedStringArray:
	var result := PackedStringArray()
	for label: Label in [_none_summoned, _empty]:
		if label.visible:
			result.append(label.text)
	return result


func lustre_action() -> Button:
	return _action


func preview() -> FacePreview:
	return _preview


## Rebuilds the lists from the circle and the cabinet. A selected stack that has left the cabinet,
## or a spirit no longer summoned, is dropped, never kept stale.
func refresh() -> void:
	if kiln == null:
		return
	var listed := listed_tiles()
	if _tile != null and not listed.any(func(each: Tile) -> bool: return each.key() == _tile.key()):
		_tile = null
	if _spirit != null and not _spirit in summoned():
		_spirit = _first_ready_spirit()
		_chosen = _first_open_lustre()
	_rebuild_spirits()
	_rebuild_stacks(listed)
	_rebuild_lustres()
	_none_summoned.visible = summoned().is_empty()
	_bond.visible = _spirit != null
	if _spirit != null:
		_bond.text = "Bond tier %s" % SpiritRules.ROMAN[circle.tier_of(_spirit)]
	_empty.visible = listed.is_empty()
	_preview.visible = _tile != null and _chosen != null
	if _preview.visible:
		_preview.show_face(_tile.with_lustre(_chosen), true)
	var refusal := ""
	if _spirit == null:
		refusal = NONE_SUMMONED
	elif _tile == null:
		refusal = "Choose a tile"
	elif _chosen == null:
		refusal = "Choose a lustre"
	else:
		refusal = circle.lustre_refusal(_spirit, _chosen)
	_action.disabled = not refusal.is_empty()
	_action.tooltip_text = refusal


func _rebuild_spirits() -> void:
	for child in _spirits.get_children():
		_spirits.remove_child(child)
		child.queue_free()
	_spirit_buttons.clear()
	var group := ButtonGroup.new()
	for record in summoned():
		var left := circle.lustres_left(record)
		var button := Button.new()
		button.text = "%s · %d left" % [record.definition.spirit_name, left]
		button.toggle_mode = true
		button.button_group = group
		button.disabled = left <= 0
		button.tooltip_text = SPENT if left <= 0 else ""
		button.set_pressed_no_signal(record == _spirit)
		button.pressed.connect(select_spirit.bind(record))
		_spirits.add_child(button)
		_spirit_buttons[record] = button


func _rebuild_stacks(listed: Array[Tile]) -> void:
	for child in _stacks.get_children():
		_stacks.remove_child(child)
		child.queue_free()
	_stack_buttons.clear()
	var group := ButtonGroup.new()
	for tile in listed:
		var button := Button.new()
		button.text = "%s ×%d" % [tile.display_name(), kiln.cabinet.count(tile)]
		button.toggle_mode = true
		button.button_group = group
		button.set_pressed_no_signal(_tile != null and tile.key() == _tile.key())
		button.pressed.connect(_on_stack_pressed.bind(tile))
		_stacks.add_child(button)
		_stack_buttons[tile.key()] = button


func _rebuild_lustres() -> void:
	for child in _lustres.get_children():
		_lustres.remove_child(child)
		child.queue_free()
	_lustre_buttons.clear()
	if _spirit == null:
		return
	var group := ButtonGroup.new()
	for candidate in circle.lustres_of(_spirit):
		var button := Button.new()
		button.text = "%s (tier %d)" % [candidate.lustre_name, candidate.tier]
		button.toggle_mode = true
		button.button_group = group
		var refusal := circle.lustre_refusal(_spirit, candidate)
		button.disabled = not refusal.is_empty()
		button.tooltip_text = refusal
		button.set_pressed_no_signal(candidate == _chosen)
		button.pressed.connect(_on_lustre_chosen.bind(candidate))
		_lustres.add_child(button)
		_lustre_buttons[candidate] = button


func _on_stack_pressed(tile: Tile) -> void:
	select(tile, _chosen)


func _on_lustre_chosen(chosen: Lustre) -> void:
	select(_tile, chosen)


func _on_lustre_pressed() -> void:
	lustre()


# A summoned spirit with lustres left, else the first summoned, else none.
func _first_ready_spirit() -> SpiritRecord:
	var all := summoned()
	for record in all:
		if circle.lustres_left(record) > 0:
			return record
	return all[0] if not all.is_empty() else null


# The spirit's first lustre it may use now, else its first.
func _first_open_lustre() -> Lustre:
	if _spirit == null:
		return null
	var lustres := circle.lustres_of(_spirit)
	for candidate in lustres:
		if circle.lustre_refusal(_spirit, candidate) == "":
			return candidate
	return lustres[0] if not lustres.is_empty() else null
