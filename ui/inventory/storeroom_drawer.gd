class_name StoreroomDrawer
extends PanelContainer
## The Inventory pinned as a drawer: a list down the right edge, below the HUD buttons, with one
## row per Storeroom entry. A row's button lifts; its toggle expands it in place to show the
## criteria, the standing text and the refusal. During a carry the drawer folds to a rail that
## names the piece in hand, says how a carry ends, and keeps every count as a chip. Mouse-only:
## nothing in it takes focus (#329). The look is a placeholder.
## https://github.com/snackpackgames/cosmicparade/issues/328
## https://github.com/snackpackgames/cosmicparade/issues/335

signal slot_pressed(definition: PieceDefinition)
signal full_menu_requested
signal minimize_requested

const FULL_MENU := "Full menu"
const MINIMIZE := "Minimize"
const RAIL_HINT := "Place · Stow · Cancel · Turn"
const CARRYING := "Carrying %s"
const WIDTH := 280.0

var _storeroom: Storeroom
var _refusal: Callable
var _standing: Callable
var _list := VBoxContainer.new()
var _rows := VBoxContainer.new()
var _row_for: Dictionary[PieceDefinition, Button] = {}
var _toggle_for: Dictionary[PieceDefinition, Button] = {}
var _details_for: Dictionary[PieceDefinition, VBoxContainer] = {}
var _rail := VBoxContainer.new()
var _carrying_label := Label.new()
var _hint_label := Label.new()
var _chips := VBoxContainer.new()
var _chip_for: Dictionary[PieceDefinition, Label] = {}
var _full_menu := Button.new()
var _minimize := Button.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -16.0
	offset_top = 144.0
	custom_minimum_size = Vector2(WIDTH, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.11, 0.2, 0.96)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	for pair in [[_full_menu, FULL_MENU, full_menu_requested], [_minimize, MINIMIZE,
			minimize_requested]]:
		var button: Button = pair[0]
		button.text = pair[1]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect((pair[2] as Signal).emit)
		buttons.add_child(button)
	column.add_child(_list)
	_rows.add_theme_constant_override("separation", 4)
	_list.add_child(_rows)
	_rail.visible = false
	_rail.add_child(_carrying_label)
	_hint_label.text = RAIL_HINT
	_rail.add_child(_hint_label)
	_rail.add_child(_chips)
	column.add_child(_rail)


## Shows `storeroom`'s entries, and follows it as it changes until called again.
func show_entries(storeroom: Storeroom, refusal: Callable, standing: Callable) -> void:
	if _storeroom != null and _storeroom.changed.is_connected(_refresh):
		_storeroom.changed.disconnect(_refresh)
	_storeroom = storeroom
	_refusal = refusal
	_standing = standing
	_storeroom.changed.connect(_refresh)
	_refresh()


func row_for(definition: PieceDefinition) -> Button:
	return _row_for.get(definition)


## The rail's count chip for `definition`, where a return lands during a carry.
func chip_for(definition: PieceDefinition) -> Label:
	return _chip_for.get(definition)


func full_menu_button() -> Button:
	return _full_menu


func minimize_button() -> Button:
	return _minimize


## Expands `definition`'s row in place, or folds it again if it is already expanded.
func expand(definition: PieceDefinition) -> void:
	if not _details_for.has(definition):
		return
	var details := _details_for[definition]
	details.visible = not details.visible
	_toggle_for[definition].set_pressed_no_signal(details.visible)


func is_expanded(definition: PieceDefinition) -> bool:
	return _details_for.has(definition) and _details_for[definition].visible


## What an expanded row shows: the criteria, then the standing text and the refusal if any.
func expanded_lines(definition: PieceDefinition) -> Array[String]:
	var lines := InventoryMenu.criteria_lines(definition)
	for extra: String in [_standing.call(definition), _refusal.call(definition)]:
		if extra != "":
			lines.append(extra)
	return lines


## Folds the drawer to its rail while `carrying`, naming `piece_name` when there is one.
func set_carrying(carrying: bool, piece_name: String) -> void:
	_list.visible = not carrying
	_rail.visible = carrying
	_carrying_label.text = CARRYING % piece_name if piece_name != "" else ""
	_carrying_label.visible = piece_name != ""


func is_rail() -> bool:
	return _rail.visible


## Everything the rail reads, one line per label.
func rail_text() -> String:
	var lines: Array[String] = []
	if _carrying_label.visible:
		lines.append(_carrying_label.text)
	lines.append(_hint_label.text)
	for chip: Label in _chip_for.values():
		lines.append(chip.text)
	return "\n".join(lines)


# Entries are only ever appended to the Storeroom, so a row is added for a new one and never
# removed.
func _refresh() -> void:
	for definition in _storeroom.entries():
		if not _row_for.has(definition):
			_add_row(definition)
		var refusal: String = _refusal.call(definition)
		var text := "%s ×%d" % [definition.piece_name, _storeroom.count(definition)]
		var row := _row_for[definition]
		row.text = text
		row.disabled = refusal != ""
		row.modulate.a = InventoryMenu.DIMMED if refusal != "" else 1.0
		_chip_for[definition].text = text
		var details := _details_for[definition]
		for line in details.get_children():
			details.remove_child(line)
			line.queue_free()
		for line_text in expanded_lines(definition):
			var label := Label.new()
			label.text = line_text
			details.add_child(label)


func _add_row(definition: PieceDefinition) -> void:
	var line := HBoxContainer.new()
	var toggle := Button.new()
	toggle.text = "▸"
	toggle.toggle_mode = true
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(expand.bind(definition))
	line.add_child(toggle)
	var glyph := FootprintGlyph.new()
	glyph.custom_minimum_size = Vector2(48, 36)
	glyph.show_piece(definition)
	line.add_child(glyph)
	var row := Button.new()
	row.focus_mode = Control.FOCUS_NONE
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.pressed.connect(slot_pressed.emit.bind(definition))
	line.add_child(row)
	_rows.add_child(line)
	var details := VBoxContainer.new()
	details.visible = false
	_rows.add_child(details)
	var chip := Label.new()
	_chips.add_child(chip)
	_row_for[definition] = row
	_toggle_for[definition] = toggle
	_details_for[definition] = details
	_chip_for[definition] = chip
