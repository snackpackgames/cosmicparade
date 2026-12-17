class_name StoreroomTray
extends PanelContainer
## The Inventory pinned as a tray: a hotbar along the bottom edge with one slot per Storeroom
## entry, each a footprint and a count badge. It stays open during a carry, so a slot clicked
## mid-carry swaps the piece in hand. Hovering a slot shows its card as the tooltip: the name, the
## criteria, the standing text and the refusal. Mouse-only: nothing in it takes focus, and a
## gamepad picks through the full menu (#329). The look is a placeholder.
## https://github.com/snackpackgames/cosmicparade/issues/328
## https://github.com/snackpackgames/cosmicparade/issues/335

signal slot_pressed(definition: PieceDefinition)
signal full_menu_requested
signal minimize_requested

const FULL_MENU := "Full menu"
const MINIMIZE := "Minimize"
const SLOT_SIZE := Vector2(96, 72)

var _storeroom: Storeroom
var _refusal: Callable
var _standing: Callable
var _slots := HBoxContainer.new()
var _slot_for: Dictionary[PieceDefinition, Button] = {}
var _badge_for: Dictionary[PieceDefinition, Label] = {}
var _full_menu := Button.new()
var _minimize := Button.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -16.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.11, 0.2, 0.95)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_slots.add_theme_constant_override("separation", 8)
	row.add_child(_slots)
	var buttons := VBoxContainer.new()
	row.add_child(buttons)
	for pair in [[_full_menu, FULL_MENU, full_menu_requested], [_minimize, MINIMIZE,
			minimize_requested]]:
		var button: Button = pair[0]
		button.text = pair[1]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect((pair[2] as Signal).emit)
		buttons.add_child(button)


## Shows `storeroom`'s entries, and follows it as it changes until called again.
func show_entries(storeroom: Storeroom, refusal: Callable, standing: Callable) -> void:
	if _storeroom != null and _storeroom.changed.is_connected(_refresh):
		_storeroom.changed.disconnect(_refresh)
	_storeroom = storeroom
	_refusal = refusal
	_standing = standing
	_storeroom.changed.connect(_refresh)
	_refresh()


func slot_for(definition: PieceDefinition) -> Button:
	return _slot_for.get(definition)


func badge_for(definition: PieceDefinition) -> Label:
	return _badge_for.get(definition)


func full_menu_button() -> Button:
	return _full_menu


func minimize_button() -> Button:
	return _minimize


# Entries are only ever appended to the Storeroom, so a slot is added for a new one and never
# removed.
func _refresh() -> void:
	for definition in _storeroom.entries():
		if not _slot_for.has(definition):
			_add_slot(definition)
		var refusal: String = _refusal.call(definition)
		var slot := _slot_for[definition]
		slot.disabled = refusal != ""
		slot.modulate.a = InventoryMenu.DIMMED if refusal != "" else 1.0
		_badge_for[definition].text = "×%d" % _storeroom.count(definition)
		var lines: Array[String] = [definition.piece_name]
		lines.append_array(InventoryMenu.criteria_lines(definition))
		for extra: String in [_standing.call(definition), refusal]:
			if extra != "":
				lines.append(extra)
		slot.tooltip_text = "\n".join(lines)


func _add_slot(definition: PieceDefinition) -> void:
	var slot := Button.new()
	slot.custom_minimum_size = SLOT_SIZE
	slot.focus_mode = Control.FOCUS_NONE
	slot.pressed.connect(slot_pressed.emit.bind(definition))
	var glyph := FootprintGlyph.new()
	glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	glyph.show_piece(definition)
	slot.add_child(glyph)
	var badge := Label.new()
	badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	badge.offset_right = -4.0
	badge.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(badge)
	_slots.add_child(slot)
	_slot_for[definition] = slot
	_badge_for[definition] = badge
