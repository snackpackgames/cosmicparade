class_name BagContents
extends VBoxContainer
## The open bag's right panel: its name, how full it is, what it is missing, each entry with a
## button that takes a copy out, and deletion behind a confirmation.
## https://github.com/snackpackgames/cosmicparade/issues/244

var _cabinet: Cabinet
var _bag: Bag
var _name_field := LineEdit.new()
var _delete := Button.new()
var _confirm := ConfirmationDialog.new()
var _lines := PackedStringArray()


func configure(cabinet: Cabinet, bag: Bag) -> void:
	_cabinet = cabinet
	_bag = bag
	custom_minimum_size = Vector2(300, 0)
	var bag_status := cabinet.status(bag)
	var rules := cabinet.rules
	_lines.clear()
	_name_field.text = bag.bag_name
	_name_field.text_submitted.connect(_rename)
	_name_field.focus_exited.connect(_on_name_focus_exited)
	add_child(_name_field)
	var meter := ProgressBar.new()
	meter.max_value = rules.max_size
	meter.value = bag_status.owned
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(0, 14)
	add_child(meter)
	var line := HBoxContainer.new()
	add_child(line)
	_line(line, "%d of %d–%d   " % [bag_status.owned, rules.min_size, rules.max_size], 15)
	CabinetStyle.state_label(line, bag_status, 15)
	_lines.append(bag_status.state_name())
	if bag_status.state == BagStatus.State.INVALID:
		_line(
			self, "Needs %d more to travel." % (rules.min_size - bag_status.owned), 13,
			CabinetStyle.STATE_COLOURS[BagStatus.State.INVALID]
		)
	for tile in bag_status.missing_tiles():
		_line(
			self, "Missing %d × %s" % [bag_status.missing[tile.key()], tile.display_name()], 13,
			CabinetStyle.STATE_COLOURS[BagStatus.State.SHORT]
		)
	for tile in bag.entries():
		_entry(tile)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(spacer)
	_delete.text = "Delete bag"
	_delete.pressed.connect(_ask_to_delete)
	add_child(_delete)
	_confirm.title = "Delete bag"
	_confirm.dialog_text = "Delete \"%s\"? The cabinet keeps its tiles." % bag.bag_name
	_confirm.confirmed.connect(_cabinet.delete_bag.bind(bag))
	add_child(_confirm)


func name_field() -> LineEdit:
	return _name_field


func delete_button() -> Button:
	return _delete


func confirm_dialog() -> ConfirmationDialog:
	return _confirm


## The status line, then the invalid and missing lines, as shown.
func lines() -> PackedStringArray:
	return _lines


func remove_button(tile: Tile) -> Button:
	for child in find_children("*", "Button", true, false):
		if child.get_meta(&"remove_key", "") == tile.key():
			return child
	return null


func _line(parent: Node, text: String, size: int, colour := Color.WHITE) -> void:
	CabinetStyle.label(parent, text, size, colour)
	if parent == self:
		_lines.append(text)


func _entry(tile: Tile) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	CabinetStyle.thumbnail(row, tile, 28)
	var tile_name := CabinetStyle.label(row, " %s" % tile.display_name(), 12)
	tile_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile_name.clip_text = true
	CabinetStyle.label(row, "×%d " % _bag.listed_of(tile), 14)
	var remove := Button.new()
	remove.text = " − "
	remove.set_meta(&"remove_key", tile.key())
	remove.set_meta(&"focus_key", "remove:" + tile.key())
	remove.pressed.connect(_cabinet.remove_from_bag.bind(_bag, tile))
	row.add_child(remove)


func _ask_to_delete() -> void:
	_confirm.popup_centered()


func _rename(new_name: String) -> void:
	if new_name.strip_edges() != _bag.bag_name:
		_cabinet.rename_bag(_bag, new_name)


func _on_name_focus_exited() -> void:
	_rename(_name_field.text)
