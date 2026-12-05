extends Control
## PROTOTYPE (#221) -- variant B: press or drag + step by step. A quick click on the Altar opens
## it; pressing and dragging carries it, so one gesture tells the two apart. The grail is a
## drawer beside the realm, not a modal: it walks clay, then glaze, then fuel, and shows one tile
## that builds up as you choose and can be turned over to read the other face.

const Data := preload("res://data.gd")
const DRAG_THRESHOLD := 10.0

var main: Control
var pressed_at := Vector2.ZERO
var pressing := false
var dragging := false
var menu: PanelContainer
var drawer: PanelContainer
var mode := ""
var step := 0
var picks := {"clay": "", "glaze": "", "fuel": "", "bag": -1, "lustre": ""}
var showing_back := false


func setup(main_node: Control) -> void:
	main = main_node
	main.state_changed.connect(_rebuild_drawer)


func on_altar_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse and mouse.button_index == MOUSE_BUTTON_LEFT:
		if mouse.pressed:
			pressing = true
			dragging = false
			pressed_at = mouse.global_position
		else:
			pressing = false
			if dragging:
				main.set_status("Put the Altar down. (A drag carries; a click opens.)")
			else:
				_show_menu()
	var motion := event as InputEventMouseMotion
	if motion and pressing:
		if not dragging and motion.global_position.distance_to(pressed_at) > DRAG_THRESHOLD:
			dragging = true
			_close_menu()
			main.set_status("Carrying the Altar…")
		if dragging:
			main.altar.position += motion.relative


func _show_menu() -> void:
	_close_menu()
	menu = Data.panel(Color(0.16, 0.14, 0.22), 10)
	menu.position = main.altar.position + Vector2(main.altar.size.x + 12, 0)
	add_child(menu)
	var box := VBoxContainer.new()
	menu.add_child(box)
	Data.button(box, "🔥 Fire a tile", func() -> void: _start("fire"))
	Data.button(box, "✦ Lustre a tile", func() -> void: _start("lustre"))
	Data.button(box, "Summon (M4)", Callable(), true)
	Data.button(box, "Cancel", _close_menu)
	main.set_status("Altar open. Drag it instead to carry it.")


func _close_menu() -> void:
	if menu:
		menu.queue_free()
		menu = null


func _start(new_mode: String) -> void:
	_close_menu()
	mode = new_mode
	step = 0
	showing_back = false
	picks = {"clay": "", "glaze": "", "fuel": "", "bag": -1, "lustre": ""}
	_rebuild_drawer()


func _rebuild_drawer() -> void:
	if drawer:
		drawer.queue_free()
		drawer = null
	if mode == "":
		return
	drawer = Data.panel(Color(0.12, 0.11, 0.17), 0)
	drawer.position = Vector2(size.x - 560, 0)
	drawer.custom_minimum_size = Vector2(560, size.y - 70)
	add_child(drawer)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	drawer.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var steps: Array = ["Clay", "Glaze", "Fuel", "Fire"]
	if mode == "lustre":
		steps = ["Tile", "Lustre", "Confirm"]
	for index in steps.size():
		var crumb := Button.new()
		crumb.text = "%d %s" % [index + 1, steps[index]]
		crumb.flat = index != step
		crumb.disabled = index > _furthest_step()
		crumb.pressed.connect(func() -> void:
			step = index
			_rebuild_drawer())
		header.add_child(crumb)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close := Button.new()
	close.text = "✕"
	close.pressed.connect(func() -> void:
		mode = ""
		_rebuild_drawer())
	header.add_child(close)
	if mode == "fire":
		_build_fire_step(box)
	else:
		_build_lustre_step(box)
	_build_tile(box)


func _furthest_step() -> int:
	if mode == "fire":
		if picks["clay"] == "":
			return 0
		if picks["glaze"] == "":
			return 1
		if picks["fuel"] == "":
			return 2
		return 3
	if picks["bag"] < 0:
		return 0
	if picks["lustre"] == "":
		return 1
	return 2


func _build_fire_step(parent: Node) -> void:
	match step:
		0:
			Data.label(parent, "Choose a clay. It sets the tile's domain and its back.", 16)
			for id: String in Data.CLAYS:
				var reason := Data.clay_locked_reason(id, main.shrines)
				var count: int = main.stock[id]
				var text := "%s  ·  %s  ·  ×%d" % [
					Data.CLAYS[id]["name"], " + ".join(PackedStringArray(Data.CLAYS[id]["domains"])),
					count]
				if reason != "":
					text += "\n🔒 " + reason
				_big_choice(parent, text, reason != "" or count == 0, "clay", id)
		1:
			Data.label(parent, "Choose a glaze. Its minerals make the front.", 16)
			for id: String in Data.GLAZES:
				var glaze: Dictionary = Data.GLAZES[id]
				var text := "%s  ·  ×%d\nfrom %s\noxidised: %s  ·  reduced: %s" % [
					glaze["name"], main.stock[id], glaze["mineral"],
					glaze["oxidation"]["look"], glaze["reduction"]["look"]]
				_big_choice(parent, text, main.stock[id] == 0, "glaze", id)
		2:
			Data.label(parent, "Choose a fuel. Its atmosphere picks the glaze's variant.", 16)
			for id: String in Data.FUELS:
				var variant: Dictionary = Data.GLAZES[picks["glaze"]][Data.FUELS[id]["atmosphere"]]
				var text := "%s  ·  ×%d\n%s → %s" % [
					Data.FUELS[id]["name"], main.stock[id], Data.FUELS[id]["atmosphere"],
					variant["look"]]
				_big_choice(parent, text, main.stock[id] == 0, "fuel", id)
		3:
			Data.label(parent, "Ready. Firing uses 1 clay, 1 glaze and 1 fuel.", 16)
			var fire_button := Data.button(parent, "  🔥 FIRE  ", _do_fire)
			fire_button.custom_minimum_size = Vector2(0, 52)


func _build_lustre_step(parent: Node) -> void:
	match step:
		0:
			Data.label(parent, "Choose an unlustred tile from the bag.", 16)
			var unlustred: Array = main.unlustred_indices()
			if unlustred.is_empty():
				Data.label(parent, "Every tile in the bag already has a lustre.", 14, Data.MUTED)
			for index: int in unlustred:
				_big_choice(parent, Data.tile_name(main.bag[index]), false, "bag", index)
		1:
			Data.label(parent, "The %s offers (bond tier %d):" % [
				Data.ENTITY["name"], Data.ENTITY["bond_tier"]], 16)
			for id: String in Data.LUSTRES:
				var reason := Data.lustre_locked_reason(id)
				var text := "%s  ·  tier %d\n%s" % [
					Data.LUSTRES[id]["name"], Data.LUSTRES[id]["tier"], Data.LUSTRES[id]["ability"]]
				if reason != "":
					text += "\n🔒 " + reason
				_big_choice(parent, text, reason != "", "lustre", id)
		2:
			Data.label(parent, "Lustre is permanent, and free.", 16)
			var button := Data.button(parent, "  ✦ LUSTRE  ", _do_lustre)
			button.custom_minimum_size = Vector2(0, 52)


func _big_choice(parent: Node, text: String, disabled: bool, slot: String, value: Variant) -> void:
	var choose := func() -> void:
		picks[slot] = value
		step += 1
		_rebuild_drawer()
	var node := Data.button(parent, text, choose, disabled)
	node.toggle_mode = true
	node.button_pressed = picks[slot] == value
	node.custom_minimum_size = Vector2(0, 54)


func _build_tile(parent: Node) -> void:
	var faces: Dictionary
	if mode == "fire":
		faces = Data.faces(picks["clay"], picks["glaze"], Data.atmosphere_of(picks["fuel"]), "")
	elif picks["bag"] >= 0 and picks["bag"] < main.bag.size():
		var tile: Dictionary = main.bag[picks["bag"]].duplicate()
		tile["lustre"] = picks["lustre"]
		faces = Data.tile_faces(tile)
	else:
		return
	var row := HBoxContainer.new()
	parent.add_child(row)
	Data.label(row, "Your tile, as it stands:", 15, Data.GOLD)
	var turn := Button.new()
	turn.text = "↻ Turn over"
	turn.pressed.connect(func() -> void:
		showing_back = not showing_back
		_rebuild_drawer())
	row.add_child(turn)
	var face: Dictionary = faces["back"] if showing_back else faces["front"]
	parent.add_child(Data.face_card(face, faces["domains"], 500))


func _do_fire() -> void:
	var picked := picks.duplicate()
	mode = ""
	main.fire(picked["clay"], picked["glaze"], picked["fuel"], main.altar_centre())


func _do_lustre() -> void:
	var picked := picks.duplicate()
	mode = ""
	main.lustre(picked["bag"], picked["lustre"], main.altar_centre())
