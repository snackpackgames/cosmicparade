class_name CabinetShelves
extends GridContainer
## The cabinet as shelves: a row per clay, a column per glaze and atmosphere. A cell holds the
## stacks of that base, unlustred first. Shown on its own it counts them; given a bag to edit, each
## stack is a button that lists a copy in it.
## https://github.com/snackpackgames/cosmicparade/issues/244

## How faint a stack the filter does not match is drawn. Filters fade and never hide.
const FADED := 0.2
const AMBER := Color(1.0, 0.7, 0.25)

## One of `&"all"`, `&"lustred"`, or a roster domain's name in lower case, such as `&"forest"`.
var filter: StringName = &"all":
	set(value):
		filter = value
		_apply_filter()

var _cabinet: Cabinet
var _roster: TileRoster
var _editing: Bag
var _cells: Array[Control] = []
var _stacks: Dictionary[String, Control] = {}
var _tiles: Dictionary[String, Tile] = {}


## The filters this roster offers: All, each domain its clays count as, and Lustred.
static func filters_for(roster: TileRoster) -> Array[StringName]:
	var kinds: Array[int] = []
	for clay in roster.clays:
		for kind in clay.domains:
			if not kinds.has(kind):
				kinds.append(kind)
	kinds.sort()
	var result: Array[StringName] = [&"all"]
	for kind in kinds:
		result.append(StringName(TileColours.domain_name(kind).to_lower()))
	result.append(&"lustred")
	return result


func configure(cabinet: Cabinet, roster: TileRoster, editing: Bag = null) -> void:
	_cabinet = cabinet
	_roster = roster
	_editing = editing
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_cells.clear()
	_stacks.clear()
	_tiles.clear()
	var cell_width := 84.0 if editing != null else 130.0
	columns = 1 + roster.glazes.size() * Atmosphere.Kind.size()
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 6)
	CabinetStyle.label(self, "")
	for glaze in roster.glazes:
		for atmosphere: Atmosphere.Kind in Atmosphere.Kind.values():
			var head := CabinetStyle.label(
				self, "%s\n%s" % [glaze.glaze_name, glaze.variant(atmosphere).look_name],
				12, CabinetStyle.MUTED
			)
			head.custom_minimum_size = Vector2(cell_width, 0)
	for clay in roster.clays:
		var name_label := CabinetStyle.label(self, clay.clay_name, 13)
		name_label.custom_minimum_size = Vector2(70 if editing != null else 110, 0)
		for glaze in roster.glazes:
			for atmosphere: Atmosphere.Kind in Atmosphere.Kind.values():
				_cells.append(_cell(Tile.create(clay, glaze, atmosphere), cell_width))
	_apply_filter()


func cell_count() -> int:
	return _cells.size()


## The control drawn for `tile`'s stack: a row on its own, a button when editing a bag.
func stack_control(tile: Tile) -> Control:
	return _stacks.get(tile.key())


## The tile the focused stack stands for, or null.
func tile_of(control: Control) -> Tile:
	for key in _stacks:
		if _stacks[key] == control:
			return _tiles[key]
	return null


func matches(tile: Tile) -> bool:
	if filter == &"all":
		return true
	if filter == &"lustred":
		return tile.lustre != null
	for kind in tile.domains():
		if StringName(TileColours.domain_name(kind).to_lower()) == filter:
			return true
	return false


func _cell(base: Tile, cell_width: float) -> Control:
	var cell := CabinetStyle.panel(Color(0.16, 0.15, 0.2), 4)
	cell.custom_minimum_size = Vector2(cell_width, 120 if _editing != null else 140)
	add_child(cell)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	cell.add_child(box)
	var stacks := _stacks_of(base)
	if stacks.is_empty():
		cell.modulate = Color(1, 1, 1, 0.35)
		CabinetStyle.label(box, "none fired", 11, CabinetStyle.MUTED)
	for tile in stacks:
		var control := _edit_button(box, tile) if _editing != null else _count_row(box, tile)
		_stacks[tile.key()] = control
		_tiles[tile.key()] = tile
	return cell


# The cabinet's stacks of `base`, and while editing any the bag lists beyond them, unlustred first.
func _stacks_of(base: Tile) -> Array[Tile]:
	var found: Dictionary[String, Tile] = {}
	var candidates: Array[Tile] = _cabinet.stacks()
	if _editing != null:
		candidates.append_array(_editing.entries())
	for tile in candidates:
		if tile.base_key() == base.base_key():
			found[tile.key()] = tile
	var keys: Array = found.keys()
	keys.sort_custom(_unlustred_first.bind(found))
	var result: Array[Tile] = []
	for key: String in keys:
		result.append(found[key])
	return result


func _unlustred_first(a: String, b: String, found: Dictionary[String, Tile]) -> bool:
	var a_plain := found[a].lustre == null
	var b_plain := found[b].lustre == null
	if a_plain != b_plain:
		return a_plain
	return a < b


func _count_row(parent: Node, tile: Tile) -> Control:
	var row := HBoxContainer.new()
	row.tooltip_text = tile.display_name()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(row)
	CabinetStyle.thumbnail(row, tile, 26 if tile.lustre != null else 34)
	CabinetStyle.label(row, " ×%d" % _cabinet.count(tile), 14)
	return row


func _edit_button(parent: Node, tile: Tile) -> Button:
	var owned := _cabinet.count(tile)
	var listed := _editing.listed_of(tile)
	var refusal := _cabinet.add_refusal(_editing, tile)
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 30 if tile.lustre != null else 36)
	button.disabled = not refusal.is_empty()
	button.tooltip_text = refusal if not refusal.is_empty() else tile.display_name()
	button.focus_mode = Control.FOCUS_ALL
	button.set_meta(&"focus_key", tile.key())
	button.pressed.connect(_on_stack_pressed.bind(tile))
	parent.add_child(button)
	var row := HBoxContainer.new()
	row.position = Vector2(3, 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	CabinetStyle.thumbnail(row, tile, 24 if tile.lustre != null else 30)
	var colour := AMBER if listed > owned else Color.WHITE
	if button.disabled:
		colour = CabinetStyle.MUTED
	CabinetStyle.label(row, " %d/%d" % [listed, owned], 13, colour)
	return button


func _on_stack_pressed(tile: Tile) -> void:
	_cabinet.add_to_bag(_editing, tile)


func _apply_filter() -> void:
	for key in _stacks:
		_stacks[key].modulate.a = 1.0 if matches(_tiles[key]) else FADED
