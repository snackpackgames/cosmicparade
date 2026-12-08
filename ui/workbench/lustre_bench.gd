class_name LustreBench
extends HBoxContainer
## The workbench's Lustre tab: the cabinet's unlustred stacks, the spirit's lustres, and the lustred
## front a choice would make. Lustring is free, moves one copy, and never ends anything. A lustre
## above the bond tier shows disabled with its reason.
## https://github.com/snackpackgames/cosmicparade/issues/241

const FACE_PREVIEW := preload("res://ui/workbench/face_preview.tscn")

var kiln: Kiln

var _tile: Tile
var _chosen: Lustre
var _stacks := VBoxContainer.new()
var _lustres := VBoxContainer.new()
var _stack_buttons: Dictionary[String, Button] = {}
var _lustre_buttons: Dictionary[Lustre, Button] = {}
var _bond := Label.new()
var _empty := Label.new()
var _preview: FacePreview
var _action := Button.new()


func _ready() -> void:
	add_theme_constant_override("separation", 24)
	var left := VBoxContainer.new()
	var stacks_heading := Label.new()
	stacks_heading.text = "Cabinet"
	left.add_child(stacks_heading)
	_empty.text = "No unlustred tiles in the cabinet"
	left.add_child(_empty)
	left.add_child(_stacks)
	add_child(left)
	var middle := VBoxContainer.new()
	middle.add_child(_bond)
	middle.add_child(_lustres)
	add_child(middle)
	var right := VBoxContainer.new()
	_preview = FACE_PREVIEW.instantiate()
	right.add_child(_preview)
	_action.text = "Lustre"
	_action.pressed.connect(_on_lustre_pressed)
	right.add_child(_action)
	add_child(right)


func setup(new_kiln: Kiln) -> void:
	kiln = new_kiln
	kiln.cabinet.changed.connect(refresh)
	var listed := listed_tiles()
	var unlocked := kiln.roster.lustre_list.unlocked(kiln.bond_tier)
	_tile = listed[0] if not listed.is_empty() else null
	_chosen = unlocked[0] if not unlocked.is_empty() else null
	refresh()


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


## Lustres one copy of the selected stack, or returns null when the kiln refuses.
func lustre() -> Tile:
	if _tile == null or _chosen == null:
		return null
	return kiln.lustre(_tile, _chosen)


func stack_button(tile: Tile) -> Button:
	return _stack_buttons.get(tile.key())


func lustre_button(chosen: Lustre) -> Button:
	return _lustre_buttons.get(chosen)


func lustre_action() -> Button:
	return _action


func preview() -> FacePreview:
	return _preview


## Rebuilds the lists from the cabinet and the bond tier. A selected stack that has left the
## cabinet is dropped, never kept stale.
func refresh() -> void:
	if kiln == null:
		return
	var listed := listed_tiles()
	if _tile != null and not listed.any(func(each: Tile) -> bool: return each.key() == _tile.key()):
		_tile = null
	_rebuild_stacks(listed)
	_rebuild_lustres()
	_bond.text = "Bond tier %s" % Kiln.ROMAN[kiln.bond_tier]
	_empty.visible = listed.is_empty()
	_preview.visible = _tile != null and _chosen != null
	if _preview.visible:
		_preview.show_face(_tile.with_lustre(_chosen), true)
	var refusal := ""
	if _tile == null:
		refusal = "Choose a tile"
	elif _chosen == null:
		refusal = "Choose a lustre"
	else:
		refusal = kiln.lustre_refusal(_chosen)
	_action.disabled = not refusal.is_empty()
	_action.tooltip_text = refusal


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
	var group := ButtonGroup.new()
	for candidate in kiln.roster.lustre_list.lustres:
		var button := Button.new()
		button.text = "%s (tier %d)" % [candidate.lustre_name, candidate.tier]
		button.toggle_mode = true
		button.button_group = group
		var refusal := kiln.lustre_refusal(candidate)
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
