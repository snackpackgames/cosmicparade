extends Control
## PROTOTYPE (#221) -- variant C: select + catalogue. Clicking the Altar selects it the way a
## piece of furniture is selected, and a context bar rises with its verbs, Carry among them.
## Fire skips slot-filling: it shows a catalogue of every tile your stock and the shrines can
## make, one card per clay x glaze x atmosphere, and you pick the tile rather than its parts.

const Data := preload("res://data.gd")

var main: Control
var selection: ReferenceRect
var bar: PanelContainer
var overlay: PanelContainer
var mode := ""
var chosen := {}
var fuel := ""
var lustre_bag := -1
var lustre_pick := ""


func setup(main_node: Control) -> void:
	main = main_node
	main.state_changed.connect(_rebuild_overlay)


func on_altar_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		_select()


func _select() -> void:
	_deselect()
	selection = ReferenceRect.new()
	selection.border_color = Data.GOLD
	selection.border_width = 3
	selection.editor_only = false
	selection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection.position = main.altar.position - Vector2(8, 8)
	selection.size = main.altar.size + Vector2(16, 16)
	add_child(selection)
	bar = Data.panel(Color(0.16, 0.14, 0.22), 18)
	bar.position = Vector2(330, 720)
	add_child(bar)
	var row := HBoxContainer.new()
	bar.add_child(row)
	Data.label(row, "Altar selected  ", 15, Data.GOLD)
	Data.button(row, "✥ Carry", func() -> void:
		main.set_status("Carry: the Altar would lift and follow the pointer (the shared carry verb)."))
	Data.button(row, "🔥 Fire", func() -> void: _open("fire"))
	Data.button(row, "✦ Lustre", func() -> void: _open("lustre"))
	Data.button(row, "Summon (M4)", Callable(), true)
	Data.button(row, "Deselect", _deselect)
	main.set_status("Altar selected, like furniture. Its verbs are on the bar.")


func _deselect() -> void:
	if selection:
		selection.queue_free()
		selection = null
	if bar:
		bar.queue_free()
		bar = null


func _open(new_mode: String) -> void:
	mode = new_mode
	chosen = {}
	fuel = ""
	lustre_bag = -1
	lustre_pick = ""
	_rebuild_overlay()


func _rebuild_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null
	if mode == "":
		return
	overlay = Data.panel(Color(0.08, 0.08, 0.12, 0.97), 0)
	overlay.size = Vector2(size.x, size.y - 70)
	add_child(overlay)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	overlay.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	var top := HBoxContainer.new()
	left.add_child(top)
	var title := "Every tile you can fire now" if mode == "fire" else "Lustre a tile from the bag"
	Data.label(top, title, 20, Data.GOLD)
	var close := Button.new()
	close.text = "✕ Close"
	close.pressed.connect(func() -> void:
		mode = ""
		_rebuild_overlay())
	top.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 640)
	left.add_child(scroll)
	var detail := VBoxContainer.new()
	detail.custom_minimum_size = Vector2(320, 0)
	columns.add_child(detail)
	if mode == "fire":
		_build_catalogue(scroll)
		_build_fire_detail(detail)
	else:
		_build_lustre_list(scroll)
		_build_lustre_detail(detail)


func _atmospheres_in_stock() -> Array:
	var result := []
	for id: String in Data.FUELS:
		var atmosphere: String = Data.FUELS[id]["atmosphere"]
		if main.available(id) and atmosphere not in result:
			result.append(atmosphere)
	return result


func _build_catalogue(scroll: ScrollContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	var atmospheres := _atmospheres_in_stock()
	for clay: String in Data.CLAYS:
		if not main.available(clay):
			continue
		var reason := Data.clay_locked_reason(clay, main.shrines)
		for glaze: String in Data.GLAZES:
			if not main.available(glaze):
				continue
			for atmosphere: String in atmospheres:
				grid.add_child(_catalogue_card(clay, glaze, atmosphere, reason))


func _catalogue_card(clay: String, glaze: String, atmosphere: String, reason: String) -> Control:
	var faces := Data.faces(clay, glaze, atmosphere, "")
	var card := Button.new()
	card.custom_minimum_size = Vector2(185, 120)
	card.toggle_mode = true
	card.button_pressed = chosen == {"clay": clay, "glaze": glaze, "atmosphere": atmosphere}
	card.disabled = reason != ""
	card.tooltip_text = reason
	card.pressed.connect(func() -> void:
		chosen = {"clay": clay, "glaze": glaze, "atmosphere": atmosphere}
		fuel = ""
		_rebuild_overlay())
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(8, 6)
	box.size = Vector2(170, 108)
	card.add_child(box)
	var band := ColorRect.new()
	band.color = faces["front"]["colour"] if reason == "" else Color(0.2, 0.2, 0.22)
	band.custom_minimum_size = Vector2(0, 26)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(band)
	var clay_band := ColorRect.new()
	clay_band.color = faces["back"]["colour"]
	clay_band.custom_minimum_size = Vector2(0, 8)
	clay_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(clay_band)
	var text := "%s · %s\n%s" % [
		Data.CLAYS[clay]["short"], Data.GLAZES[glaze]["short"], Data.GLAZES[glaze][atmosphere]["look"]]
	if reason != "":
		text = "🔒 %s · %s\n%s" % [Data.CLAYS[clay]["short"], Data.GLAZES[glaze]["short"], reason]
	var caption := Data.label(box, text, 12, Data.MUTED if reason != "" else Color.WHITE)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


func _build_fire_detail(parent: Node) -> void:
	if chosen.is_empty():
		Data.label(parent, "Pick a tile on the left to read both faces.", 15, Data.MUTED)
		Data.label(parent, "Greyed cards need a shrine reaching the Altar.", 13, Data.MUTED)
		return
	var faces := Data.faces(chosen["clay"], chosen["glaze"], chosen["atmosphere"], "")
	parent.add_child(Data.face_card(faces["front"], faces["domains"], 320))
	parent.add_child(Data.face_card(faces["back"], faces["domains"], 320))
	Data.label(parent, "Burn which %s fuel?" % chosen["atmosphere"], 14, Data.GOLD)
	for id: String in Data.FUELS:
		if Data.FUELS[id]["atmosphere"] != chosen["atmosphere"]:
			continue
		var choose := func() -> void:
			fuel = id
			_rebuild_overlay()
		var text := "%s ×%d" % [Data.FUELS[id]["name"], main.stock[id]]
		var node := Data.button(parent, text, choose, not main.available(id))
		node.toggle_mode = true
		node.button_pressed = fuel == id
	var do_fire := func() -> void:
		var picked := chosen.duplicate()
		var picked_fuel := fuel
		chosen = {}
		fuel = ""
		main.fire(picked["clay"], picked["glaze"], picked_fuel, main.altar_centre())
	var fire_button := Data.button(parent, "  🔥 FIRE THIS TILE  ", do_fire, fuel == "")
	fire_button.custom_minimum_size = Vector2(0, 48)


func _build_lustre_list(scroll: ScrollContainer) -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for index in main.bag.size():
		var tile: Dictionary = main.bag[index]
		var row := HBoxContainer.new()
		list.add_child(row)
		var name_label := Data.label(row, Data.tile_name(tile), 14)
		name_label.custom_minimum_size = Vector2(330, 0)
		if tile["lustre"] != "":
			name_label.add_theme_color_override("font_color", Data.GOLD)
			Data.label(row, "(lustred, permanent)", 13, Data.MUTED)
			continue
		for id: String in Data.LUSTRES:
			var reason := Data.lustre_locked_reason(id)
			var text: String = Data.LUSTRES[id]["name"]
			if reason != "":
				text = "🔒 " + text
			var choose := func() -> void:
				lustre_bag = index
				lustre_pick = id
				_rebuild_overlay()
			var node := Data.button(row, text, choose, reason != "")
			node.tooltip_text = reason if reason != "" else Data.LUSTRES[id]["ability"]
			node.toggle_mode = true
			node.button_pressed = lustre_bag == index and lustre_pick == id


func _build_lustre_detail(parent: Node) -> void:
	Data.label(parent, "The %s is here (bond tier %d)." % [
		Data.ENTITY["name"], Data.ENTITY["bond_tier"]], 14, Data.MUTED)
	if lustre_bag < 0 or lustre_bag >= main.bag.size() or lustre_pick == "":
		Data.label(parent, "Pick a lustre on a tile's row.", 15, Data.MUTED)
		return
	var tile: Dictionary = main.bag[lustre_bag].duplicate()
	tile["lustre"] = lustre_pick
	var faces := Data.tile_faces(tile)
	parent.add_child(Data.face_card(faces["front"], faces["domains"], 320))
	var do_lustre := func() -> void:
		var picked := [lustre_bag, lustre_pick]
		lustre_bag = -1
		lustre_pick = ""
		main.lustre(picked[0], picked[1], main.altar_centre())
	var button := Data.button(parent, "  ✦ LUSTRE: permanent, free  ", do_lustre)
	button.custom_minimum_size = Vector2(0, 48)
