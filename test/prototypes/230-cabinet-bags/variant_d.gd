extends Control
## PROTOTYPE (#230) -- D: the mix chosen after A, B and C. B's Bags tab of deckboxes and B's
## Cabinet tab of shelves; opening a box goes to A's split view, with B's shelves in the middle
## pane and A's filter chips dimming the cells that don't match. Click a shelf tile to add a copy.

const Data := preload("res://data.gd")
const ATMOSPHERES := ["oxidation", "reduction"]
const FILTERS := ["All", "Forest", "Flame", "Lustred"]

var main: Control
var page := "bags"
var filter := "All"


func _ready() -> void:
	main.state_changed.connect(_rebuild)


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	var frame := Data.panel(Color(0.11, 0.11, 0.16), 14, 14)
	frame.position = Vector2(16, 16)
	frame.size = Vector2(1160, 800)
	add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	frame.add_child(box)
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	for name: String in ["bags", "cabinet"]:
		var tab := Data.button(tabs, "  %s  " % name.capitalize(), _go.bind(name))
		tab.toggle_mode = true
		tab.button_pressed = page == name or (page == "bag" and name == "bags")
	if page == "bags":
		_boxes(box)
	elif page == "cabinet":
		_filter_bar(box)
		_shelves(box, false, 130)
	else:
		_split(box)


func _go(target: String) -> void:
	page = target
	_rebuild()


func _open(index: int) -> void:
	main.selected_bag = index
	_go("bag")


# --- Bags tab: B's deckboxes -------------------------------------------------------------------

func _boxes(parent: Node) -> void:
	Data.label(parent, "Choose up to %d bags to travel. You pick one on arrival.   Travelling %d/%d"
			% [Data.SHORTLIST, main.travelling_count(), Data.SHORTLIST], 14, Data.MUTED)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	parent.add_child(grid)
	for index in main.bags.size():
		var bag: Dictionary = main.bags[index]
		var info: Dictionary = main.status(bag)
		var card := Data.panel(Color(0.2, 0.17, 0.13), 14)
		card.custom_minimum_size = Vector2(260, 270)
		var style: StyleBoxFlat = card.get_theme_stylebox("panel")
		style.set_border_width_all(4 if bag["travelling"] else 1)
		style.border_color = Data.GOLD if bag["travelling"] else Color(0.4, 0.35, 0.3)
		grid.add_child(card)
		var inner := VBoxContainer.new()
		card.add_child(inner)
		Data.label(inner, bag["name"], 18)
		var fan := HBoxContainer.new()
		fan.add_theme_constant_override("separation", -14)
		inner.add_child(fan)
		var shown := 0
		for tile_key: String in bag["entries"]:
			if shown < 6:
				fan.add_child(Data.swatch(tile_key, 40))
				shown += 1
		Data.label(inner, "%d tiles  (%d–%d)" % [info["owned"], Data.MIN_SIZE, Data.MAX_SIZE], 15)
		Data.status_chip(inner, info)
		if info["state"] == "invalid":
			Data.label(inner, "%d more to travel" % (Data.MIN_SIZE - info["owned"]), 12,
					Data.STATUS_COLOURS["invalid"])
		elif info["state"] == "short":
			Data.label(inner, "%d missing, plays with the rest" % (info["listed"] - info["owned"]),
					12, Data.STATUS_COLOURS["short"])
		var refusal: String = main.travel_refusal(bag)
		var travel := Data.button(inner, "✈ Travelling" if bag["travelling"] else "Mark to travel",
				main.toggle_travel.bind(index), refusal != "" and not bag["travelling"])
		travel.tooltip_text = refusal
		Data.button(inner, "Open", _open.bind(index))
	var add := Data.panel(Color(0.14, 0.14, 0.18), 14)
	add.custom_minimum_size = Vector2(260, 270)
	grid.add_child(add)
	var create := func() -> void:
		main.new_bag()
		_go("bag")
	Data.button(add, "+ New bag", create)


# --- Shelves, shared by the Cabinet tab and the editor -----------------------------------------

func _filter_bar(parent: Node) -> void:
	var bar := HBoxContainer.new()
	parent.add_child(bar)
	for name: String in FILTERS:
		var chip := Data.button(bar, name, func() -> void:
			filter = name
			_rebuild())
		chip.toggle_mode = true
		chip.button_pressed = filter == name


func _matches(tile_key: String) -> bool:
	if filter == "Lustred":
		return Data.parts(tile_key)["lustre"] != ""
	if filter in ["Forest", "Flame"]:
		return filter in Data.domains_of(tile_key)
	return true


## A row per clay, a column per glaze and atmosphere. In the editor each tile in a cell is a
## button that adds a copy and shows "in bag / owned"; on the Cabinet tab it shows the count.
func _shelves(parent: Node, in_bag: bool, cell_width: float) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 6 if in_bag else 8)
	grid.add_theme_constant_override("v_separation", 6 if in_bag else 8)
	scroll.add_child(grid)
	Data.label(grid, "", 13)
	for glaze: String in Data.GLAZES:
		for atmosphere: String in ATMOSPHERES:
			var head := Data.label(grid, "%s\n%s" % [Data.GLAZES[glaze]["name"],
					Data.GLAZES[glaze][atmosphere]["look"]], 12, Data.MUTED)
			head.custom_minimum_size = Vector2(cell_width, 0)
	for clay: String in Data.CLAYS:
		var name := Data.label(grid, Data.CLAYS[clay]["name"], 13)
		name.custom_minimum_size = Vector2(64 if in_bag else 120, 0)
		for glaze: String in Data.GLAZES:
			for atmosphere: String in ATMOSPHERES:
				grid.add_child(_cell(clay, glaze, atmosphere, in_bag, cell_width))


func _cell(clay: String, glaze: String, atmosphere: String, in_bag: bool,
		cell_width: float) -> Control:
	var cell := Data.panel(Color(0.16, 0.15, 0.2), 6, 4)
	cell.custom_minimum_size = Vector2(cell_width, 130 if in_bag else 150)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	cell.add_child(box)
	var keys: Array = [Data.key(clay, glaze, atmosphere)]
	for lustre: String in Data.LUSTRES:
		keys.append(Data.key(clay, glaze, atmosphere, lustre))
	var any := false
	var bag: Dictionary = main.bags[main.selected_bag]
	for tile_key: String in keys:
		var owned: int = main.cabinet.get(tile_key, 0)
		var listed: int = bag["entries"].get(tile_key, 0) if in_bag else 0
		if owned <= 0 and listed <= 0:
			continue
		any = true
		var lustred: bool = Data.parts(tile_key)["lustre"] != ""
		var line: Control
		if in_bag:
			line = _add_button(bag, tile_key, owned, listed, lustred)
		else:
			line = HBoxContainer.new()
			line.add_child(Data.swatch(tile_key, 26 if lustred else 34))
			Data.label(line, " ×%d" % owned, 14)
			line.tooltip_text = Data.name_of(tile_key)
		if not _matches(tile_key):
			line.modulate = Color(1, 1, 1, 0.2)
		box.add_child(line)
	if not any:
		cell.modulate = Color(1, 1, 1, 0.35)
		Data.label(box, "none fired", 11, Data.MUTED)
	return cell


func _add_button(bag: Dictionary, tile_key: String, owned: int, listed: int,
		lustred: bool) -> Button:
	var refusal: String = main.add_refusal(bag, tile_key)
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 30 if lustred else 36)
	button.tooltip_text = Data.name_of(tile_key) + ("\n" + refusal if refusal != "" else "")
	button.pressed.connect(main.add.bind(main.selected_bag, tile_key))
	var line := HBoxContainer.new()
	line.position = Vector2(3, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(line)
	line.add_child(Data.swatch(tile_key, 24 if lustred else 30))
	var colour := Data.STATUS_COLOURS["short"] if listed > owned else Color.WHITE
	if refusal != "":
		colour = Data.MUTED
	var count := Data.label(line, " %d/%d" % [listed, owned], 13, colour)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button


# --- The open bag: A's split view --------------------------------------------------------------

func _split(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	_rail(row)
	var middle := VBoxContainer.new()
	middle.custom_minimum_size = Vector2(620, 0)
	row.add_child(middle)
	var top := HBoxContainer.new()
	middle.add_child(top)
	Data.label(top, "CABINET   ", 13, Data.MUTED)
	_filter_bar(top)
	Data.label(middle, "Click a tile to add a copy. Each tile: in this bag / owned.", 12,
			Data.MUTED)
	_shelves(middle, true, 84)
	_contents(row)


func _rail(parent: Node) -> void:
	var rail := Data.panel(Color(0.14, 0.14, 0.19), 8, 8)
	rail.custom_minimum_size = Vector2(190, 0)
	parent.add_child(rail)
	var box := VBoxContainer.new()
	rail.add_child(box)
	Data.button(box, "← All bags", _go.bind("bags"))
	Data.label(box, "Travelling %d/%d" % [main.travelling_count(), Data.SHORTLIST], 12,
			Data.MUTED)
	for index in main.bags.size():
		var bag: Dictionary = main.bags[index]
		var info: Dictionary = main.status(bag)
		var card := Data.panel(Color(0.24, 0.22, 0.3) if index == main.selected_bag
				else Color(0.17, 0.17, 0.22), 6, 6)
		box.add_child(card)
		var inner := VBoxContainer.new()
		card.add_child(inner)
		var pick := Data.button(inner, bag["name"], main.select.bind(index))
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.clip_text = true
		var line := HBoxContainer.new()
		inner.add_child(line)
		Data.label(line, "%d  " % info["owned"], 12, Data.MUTED)
		Data.status_chip(line, info)
		var travel := CheckBox.new()
		travel.text = "Travels"
		travel.button_pressed = bag["travelling"]
		travel.disabled = main.travel_refusal(bag) != "" and not bag["travelling"]
		travel.tooltip_text = main.travel_refusal(bag)
		travel.toggled.connect(func(_on: bool) -> void: main.toggle_travel(index))
		inner.add_child(travel)


func _contents(parent: Node) -> void:
	var side := Data.panel(Color(0.14, 0.14, 0.19), 8, 10)
	side.custom_minimum_size = Vector2(300, 0)
	parent.add_child(side)
	var box := VBoxContainer.new()
	side.add_child(box)
	var bag: Dictionary = main.bags[main.selected_bag]
	var info: Dictionary = main.status(bag)
	var title := LineEdit.new()
	title.text = bag["name"]
	title.text_submitted.connect(func(text: String) -> void: main.rename(main.selected_bag, text))
	box.add_child(title)
	var meter := ProgressBar.new()
	meter.max_value = Data.MAX_SIZE
	meter.value = info["owned"]
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(0, 14)
	box.add_child(meter)
	var line := HBoxContainer.new()
	box.add_child(line)
	Data.label(line, "%d of %d–%d   " % [info["owned"], Data.MIN_SIZE, Data.MAX_SIZE], 15)
	Data.status_chip(line, info)
	if info["state"] == "invalid":
		Data.label(box, "Needs %d more to travel." % (Data.MIN_SIZE - info["owned"]), 13,
				Data.STATUS_COLOURS["invalid"])
	for tile_key: String in info["missing"]:
		Data.label(box, "Missing %d × %s" % [info["missing"][tile_key], Data.name_of(tile_key)],
				13, Data.STATUS_COLOURS["short"])
	var keys: Array = bag["entries"].keys()
	keys.sort()
	for tile_key: String in keys:
		var entry := HBoxContainer.new()
		box.add_child(entry)
		entry.add_child(Data.swatch(tile_key, 28))
		var name := Data.label(entry, " %s" % Data.name_of(tile_key), 12)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		Data.label(entry, "×%d " % bag["entries"][tile_key], 14)
		Data.button(entry, " − ", main.remove.bind(main.selected_bag, tile_key))


func capture_step() -> void:
	filter = "Flame"
	_open(1)
