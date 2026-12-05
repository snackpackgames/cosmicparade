extends Control
## PROTOTYPE (#221) -- variant A: action ring + workbench. Clicking the Altar raises a ring of
## its verbs, so opening it never collides with carry: Carry is just another verb on the ring.
## Fire and Lustre share one modal workbench where every slot and the full preview are visible at
## once.

const Data := preload("res://data.gd")

var main: Control
var ring: Control
var window: PanelContainer
var mode := "fire"
var clay := ""
var glaze := ""
var fuel := ""
var bag_pick := -1
var lustre_pick := ""
var open := false


func setup(main_node: Control) -> void:
	main = main_node
	main.state_changed.connect(_rebuild_window)


func on_altar_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		_show_ring()


func _show_ring() -> void:
	_close_ring()
	ring = Control.new()
	ring.size = size
	add_child(ring)
	var catcher := ColorRect.new()
	catcher.color = Color(0, 0, 0, 0.25)
	catcher.size = size
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_ring())
	ring.add_child(catcher)
	var centre: Vector2 = main.altar_centre() - global_position
	var verbs := [
		["Summon\n(M4)", Vector2(0, -120), Callable(), true],
		["Fire", Vector2(150, 0), func() -> void: _open("fire"), false],
		["Lustre", Vector2(0, 120), func() -> void: _open("lustre"), false],
		["Carry", Vector2(-150, 0), _carry, false],
	]
	for verb: Array in verbs:
		var node := Button.new()
		node.text = verb[0]
		node.disabled = verb[3]
		node.custom_minimum_size = Vector2(96, 56)
		node.position = centre + verb[1] - node.custom_minimum_size / 2
		if not verb[3]:
			node.pressed.connect(verb[2])
		ring.add_child(node)
	main.set_status("Ring open: pick a verb. Click outside to close.")


func _close_ring() -> void:
	if ring:
		ring.queue_free()
		ring = null


func _carry() -> void:
	_close_ring()
	main.set_status("Carry: the Altar would lift and follow the pointer (the shared carry verb).")


func _open(new_mode: String) -> void:
	_close_ring()
	mode = new_mode
	open = true
	main.set_status("Workbench open over the realm.")
	_rebuild_window()


func _close_window() -> void:
	if window:
		window.queue_free()
		window = null


func _rebuild_window() -> void:
	_close_window()
	if not open:
		return
	window = Data.panel(Color(0.13, 0.12, 0.18), 12)
	window.position = Vector2(30, 60)
	window.custom_minimum_size = Vector2(1120, 560)
	add_child(window)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	window.add_child(box)
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	for tab: String in ["fire", "lustre"]:
		var node := Button.new()
		node.text = tab.capitalize()
		node.toggle_mode = true
		node.button_pressed = mode == tab
		node.pressed.connect(func() -> void:
			mode = tab
			_rebuild_window())
		tabs.add_child(node)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	var close := Button.new()
	close.text = "Close ✕"
	close.pressed.connect(func() -> void:
		open = false
		_close_window())
	tabs.add_child(close)
	if mode == "fire":
		_build_fire(box)
	else:
		_build_lustre(box)


func _build_fire(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var clay_column := _column(row, "1 · Clay (sets the domain, and the back)")
	for id: String in Data.CLAYS:
		var reason := Data.clay_locked_reason(id, main.shrines)
		var count: int = main.stock[id]
		var text := "%s  ×%d" % [Data.CLAYS[id]["name"], count]
		var node := _choice(clay_column, text, clay == id, reason != "" or count == 0,
				func() -> void:
					clay = id
					_rebuild_window())
		node.tooltip_text = reason
		if reason != "":
			Data.label(clay_column, "   🔒 " + reason, 12, Data.MUTED)
	var glaze_column := _column(row, "2 · Glaze (minerals: the front)")
	for id: String in Data.GLAZES:
		var count: int = main.stock[id]
		_choice(glaze_column, "%s  ×%d" % [Data.GLAZES[id]["name"], count], glaze == id,
				count == 0, func() -> void:
					glaze = id
					_rebuild_window())
		Data.label(glaze_column, "   from " + Data.GLAZES[id]["mineral"], 12, Data.MUTED)
	var fuel_column := _column(row, "3 · Fuel (picks the atmosphere)")
	for id: String in Data.FUELS:
		var count: int = main.stock[id]
		var text := "%s → %s  ×%d" % [Data.FUELS[id]["name"], Data.FUELS[id]["atmosphere"], count]
		_choice(fuel_column, text, fuel == id, count == 0, func() -> void:
			fuel = id
			_rebuild_window())
	var faces := Data.faces(clay, glaze, Data.atmosphere_of(fuel), "")
	var preview := VBoxContainer.new()
	row.add_child(preview)
	Data.label(preview, "Preview: exactly the tile you will get", 15, Data.GOLD)
	var cards := HBoxContainer.new()
	preview.add_child(cards)
	cards.add_child(Data.face_card(faces["front"], faces["domains"], 240))
	cards.add_child(Data.face_card(faces["back"], faces["domains"], 240))
	var can_fire := clay != "" and glaze != "" and fuel != ""
	if can_fire and not (main.available(clay) and main.available(glaze) and main.available(fuel)):
		can_fire = false
	if can_fire and Data.clay_locked_reason(clay, main.shrines) != "":
		can_fire = false
	var do_fire := func() -> void:
		var picked := [clay, glaze, fuel]
		clay = ""
		glaze = ""
		fuel = ""
		main.fire(picked[0], picked[1], picked[2], main.altar_centre())
	var fire_button := Data.button(parent, "  FIRE: uses 1 clay, 1 glaze, 1 fuel  ", do_fire,
			not can_fire)
	fire_button.custom_minimum_size = Vector2(0, 48)


func _build_lustre(parent: Node) -> void:
	Data.label(parent, "The %s is here (bond tier %d). Lustring is free, and permanent." % [
		Data.ENTITY["name"], Data.ENTITY["bond_tier"]], 15, Data.MUTED)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var tiles := _column(row, "1 · An unlustred tile from the bag")
	var unlustred: Array = main.unlustred_indices()
	if unlustred.is_empty():
		Data.label(tiles, "Every tile in the bag already has a lustre.", 13, Data.MUTED)
	for index: int in unlustred:
		_choice(tiles, Data.tile_name(main.bag[index]), bag_pick == index, false, func() -> void:
			bag_pick = index
			_rebuild_window())
	var lustres := _column(row, "2 · A lustre the Warden offers")
	for id: String in Data.LUSTRES:
		var reason := Data.lustre_locked_reason(id)
		var text := "%s (tier %d)" % [Data.LUSTRES[id]["name"], Data.LUSTRES[id]["tier"]]
		_choice(lustres, text, lustre_pick == id, reason != "", func() -> void:
			lustre_pick = id
			_rebuild_window())
		if reason != "":
			Data.label(lustres, "   🔒 " + reason, 12, Data.MUTED)
	var preview := VBoxContainer.new()
	row.add_child(preview)
	Data.label(preview, "Preview of the lustred front", 15, Data.GOLD)
	var valid: bool = bag_pick >= 0 and bag_pick < main.bag.size()
	valid = valid and main.bag[bag_pick]["lustre"] == ""
	if valid:
		var tile: Dictionary = main.bag[bag_pick].duplicate()
		tile["lustre"] = lustre_pick
		var faces := Data.tile_faces(tile)
		preview.add_child(Data.face_card(faces["front"], faces["domains"], 300))
	var can_lustre: bool = valid and lustre_pick != ""
	var do_lustre := func() -> void:
		var picked := [bag_pick, lustre_pick]
		bag_pick = -1
		lustre_pick = ""
		main.lustre(picked[0], picked[1], main.altar_centre())
	var button := Data.button(parent, "  LUSTRE: permanent, free  ", do_lustre, not can_lustre)
	button.custom_minimum_size = Vector2(0, 48)


func _column(parent: Node, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(190, 0)
	parent.add_child(column)
	Data.label(column, title, 14, Data.GOLD)
	return column


func _choice(parent: Node, text: String, chosen: bool, disabled: bool, action: Callable) -> Button:
	var node := Data.button(parent, text, action, disabled)
	node.toggle_mode = true
	node.button_pressed = chosen
	return node
