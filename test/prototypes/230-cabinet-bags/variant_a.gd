extends Control
## PROTOTYPE (#230) -- A: split editor. Bags down the left, each with a travel checkbox; the
## cabinet as a filterable grid in the middle; the open bag's contents on the right. Clicking a
## cabinet tile adds a copy, and a tile that can't go in is dimmed with the reason as a tooltip.

const Data := preload("res://data.gd")
const FILTERS := ["All", "Forest", "Flame", "Lustred"]

var main: Control
var filter := "All"
var sort_by_glaze := false


func _ready() -> void:
	main.state_changed.connect(_rebuild)


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	var row := HBoxContainer.new()
	row.position = Vector2(16, 16)
	row.size = Vector2(1150, 800)
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	_bag_rail(row)
	_cabinet(row)
	_contents(row)


func _bag_rail(parent: Node) -> void:
	var rail := Data.panel(Color(0.12, 0.12, 0.17))
	rail.custom_minimum_size = Vector2(250, 790)
	parent.add_child(rail)
	var box := VBoxContainer.new()
	rail.add_child(box)
	Data.label(box, "BAGS", 13, Data.MUTED)
	Data.label(box, "Travelling %d/%d" % [main.travelling_count(), Data.SHORTLIST], 13,
			Data.MUTED)
	for index in main.bags.size():
		var bag: Dictionary = main.bags[index]
		var info: Dictionary = main.status(bag)
		var card := Data.panel(Color(0.2, 0.2, 0.28) if index == main.selected_bag
				else Color(0.15, 0.15, 0.2), 8, 8)
		box.add_child(card)
		var inner := VBoxContainer.new()
		card.add_child(inner)
		var pick := Data.button(inner, bag["name"], main.select.bind(index))
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var line := HBoxContainer.new()
		inner.add_child(line)
		Data.label(line, "%d tiles  " % info["owned"], 13, Data.MUTED)
		Data.status_chip(line, info)
		var travel := CheckBox.new()
		travel.text = "Travels"
		travel.button_pressed = bag["travelling"]
		travel.tooltip_text = main.travel_refusal(bag)
		travel.toggled.connect(func(_on: bool) -> void: main.toggle_travel(index))
		inner.add_child(travel)
	Data.button(box, "+ New bag", main.new_bag)


func _cabinet(parent: Node) -> void:
	var area := VBoxContainer.new()
	area.custom_minimum_size = Vector2(540, 790)
	parent.add_child(area)
	Data.label(area, "CABINET", 13, Data.MUTED)
	var bar := HBoxContainer.new()
	area.add_child(bar)
	for name: String in FILTERS:
		var chip := Data.button(bar, name, func() -> void:
			filter = name
			_rebuild())
		chip.toggle_mode = true
		chip.button_pressed = filter == name
	Data.label(bar, "   Sort:", 13, Data.MUTED)
	var sort := Data.button(bar, "by glaze" if sort_by_glaze else "by clay", func() -> void:
		sort_by_glaze = not sort_by_glaze
		_rebuild())
	sort.flat = false
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	var bag: Dictionary = main.bags[main.selected_bag]
	for tile_key: String in _visible_keys():
		var refusal: String = main.add_refusal(bag, tile_key)
		var card := Button.new()
		card.custom_minimum_size = Vector2(100, 128)
		card.tooltip_text = Data.name_of(tile_key) + ("\n" + refusal if refusal != "" else "")
		card.pressed.connect(main.add.bind(main.selected_bag, tile_key))
		card.modulate = Color(1, 1, 1, 0.45) if refusal != "" else Color.WHITE
		grid.add_child(card)
		var stack := VBoxContainer.new()
		stack.position = Vector2(14, 6)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(stack)
		stack.add_child(Data.swatch(tile_key, 72, main.cabinet[tile_key]))
		var in_bag: int = bag["entries"].get(tile_key, 0)
		var note := Data.label(stack, "in bag %d" % in_bag if in_bag > 0 else "", 12, Data.GOLD)
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _visible_keys() -> Array:
	var keys: Array = []
	for tile_key: String in main.cabinet:
		if main.cabinet[tile_key] <= 0:
			continue
		var tile := Data.parts(tile_key)
		if filter == "Lustred" and tile["lustre"] == "":
			continue
		if filter in ["Forest", "Flame"] and not filter in Data.domains_of(tile_key):
			continue
		keys.append(tile_key)
	keys.sort_custom(func(a: String, b: String) -> bool:
		var pa := Data.parts(a)
		var pb := Data.parts(b)
		if sort_by_glaze:
			return [pa["glaze"], pa["atmosphere"], pa["clay"], pa["lustre"]] < \
					[pb["glaze"], pb["atmosphere"], pb["clay"], pb["lustre"]]
		return a < b)
	return keys


func _contents(parent: Node) -> void:
	var side := Data.panel(Color(0.12, 0.12, 0.17))
	side.custom_minimum_size = Vector2(330, 790)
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
	meter.min_value = 0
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
		entry.add_child(Data.swatch(tile_key, 30))
		var name := Data.label(entry, " %s" % Data.name_of(tile_key), 13)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		Data.label(entry, "×%d " % bag["entries"][tile_key], 14)
		Data.button(entry, " − ", main.remove.bind(main.selected_bag, tile_key))


func capture_step() -> void:
	filter = "Flame"
	main.select(1)
