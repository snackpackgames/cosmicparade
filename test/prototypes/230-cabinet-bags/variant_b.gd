extends Control
## PROTOTYPE (#230) -- B: deckboxes, then shelves. Two tabs like the Altar's workbench (#221):
## Bags shows every bag as a box with its travel toggle; Cabinet shows every owned tile as
## shelves, one row per clay and one column per glaze and atmosphere. Opening a box shows the
## same shelves with "in bag / owned" in each cell and its own + and -.

const Data := preload("res://data.gd")
const ATMOSPHERES := ["oxidation", "reduction"]

var main: Control
var page := "bags"


func _ready() -> void:
	main.state_changed.connect(_rebuild)


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	var frame := Data.panel(Color(0.11, 0.11, 0.16), 14, 18)
	frame.position = Vector2(16, 16)
	frame.size = Vector2(1150, 800)
	add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	for name: String in ["bags", "cabinet"]:
		var tab := Data.button(tabs, "  %s  " % name.capitalize(), _go.bind(name))
		tab.toggle_mode = true
		tab.button_pressed = page == name
	if page == "bags":
		_boxes(box)
	elif page == "cabinet":
		_shelves(box, false)
	else:
		_open_bag(box)


func _go(target: String) -> void:
	page = target
	_rebuild()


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
		card.custom_minimum_size = Vector2(250, 270)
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
				main.toggle_travel.bind(index), refusal != "")
		travel.tooltip_text = refusal
		var edit := func() -> void:
			main.selected_bag = index
			_go("bag")
		Data.button(inner, "Open", edit)
	var add := Data.panel(Color(0.14, 0.14, 0.18), 14)
	add.custom_minimum_size = Vector2(250, 270)
	grid.add_child(add)
	var create := func() -> void:
		main.new_bag()
		_go("bag")
	Data.button(add, "+ New bag", create)


## The cabinet as shelves: a row per clay, a column per glaze and atmosphere. In a bag, each cell
## also counts what the bag lists and has its own + and -.
func _shelves(parent: Node, in_bag: bool) -> void:
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	Data.label(grid, "", 13)
	for glaze: String in Data.GLAZES:
		for atmosphere: String in ATMOSPHERES:
			var head := Data.label(grid, "%s\n%s" % [Data.GLAZES[glaze]["name"],
					Data.GLAZES[glaze][atmosphere]["look"]], 13, Data.MUTED)
			head.custom_minimum_size = Vector2(130, 0)
	for clay: String in Data.CLAYS:
		var name := Data.label(grid, Data.CLAYS[clay]["name"], 14)
		name.custom_minimum_size = Vector2(120, 0)
		for glaze: String in Data.GLAZES:
			for atmosphere: String in ATMOSPHERES:
				grid.add_child(_cell(clay, glaze, atmosphere, in_bag))


func _cell(clay: String, glaze: String, atmosphere: String, in_bag: bool) -> Control:
	var cell := Data.panel(Color(0.16, 0.15, 0.2), 6, 6)
	cell.custom_minimum_size = Vector2(130, 150)
	var box := VBoxContainer.new()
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
		var line := HBoxContainer.new()
		box.add_child(line)
		line.add_child(Data.swatch(tile_key, 34 if Data.parts(tile_key)["lustre"] == "" else 26))
		if in_bag:
			var colour := Data.STATUS_COLOURS["short"] if listed > owned else Color.WHITE
			Data.label(line, " %d/%d" % [listed, owned], 13, colour)
			Data.button(line, "−", main.remove.bind(main.selected_bag, tile_key), listed == 0)
			var refusal: String = main.add_refusal(bag, tile_key)
			var plus := Data.button(line, "+", main.add.bind(main.selected_bag, tile_key),
					refusal != "")
			plus.tooltip_text = refusal
		else:
			Data.label(line, " ×%d" % owned, 14)
	if not any:
		cell.modulate = Color(1, 1, 1, 0.35)
		Data.label(box, "none fired", 11, Data.MUTED)
	return cell


func _open_bag(parent: Node) -> void:
	var bag: Dictionary = main.bags[main.selected_bag]
	var info: Dictionary = main.status(bag)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	parent.add_child(top)
	Data.button(top, "← Bags", _go.bind("bags"))
	var title := LineEdit.new()
	title.text = bag["name"]
	title.custom_minimum_size = Vector2(220, 0)
	title.text_submitted.connect(func(text: String) -> void: main.rename(main.selected_bag, text))
	top.add_child(title)
	var meter := ProgressBar.new()
	meter.max_value = Data.MAX_SIZE
	meter.value = info["owned"]
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(260, 18)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(meter)
	Data.label(top, "%d of %d–%d" % [info["owned"], Data.MIN_SIZE, Data.MAX_SIZE], 16)
	Data.status_chip(top, info)
	Data.label(parent, "Each cell: listed in this bag / owned. Copy cap %d per cell, lustred or not."
			% Data.COPY_CAP, 13, Data.MUTED)
	_shelves(parent, true)


func capture_step() -> void:
	main.selected_bag = 1
	_go("bag")
