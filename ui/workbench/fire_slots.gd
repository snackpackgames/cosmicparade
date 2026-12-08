class_name FireSlots
extends HBoxContainer
## The Fire tab's slot columns, the default view: one column of toggles per slot (clay, glaze and
## fuel), the two faces of the tile they would make, and a Fire button. Nothing is hidden: a locked
## clay or an empty material shows disabled, with its reason as the tooltip.
## https://github.com/snackpackgames/cosmicparade/issues/240

signal fired(tiles: Array[Tile])

const FACE_PREVIEW := preload("res://ui/workbench/face_preview.tscn")

var kiln: Kiln
var reading: AltarReading
var clay: Clay
var glaze: Glaze
var fuel: Fuel

var _buttons: Dictionary[GameData, Button] = {}
var _columns := HBoxContainer.new()
var _front: FacePreview
var _back: FacePreview
var _fire := Button.new()


func _ready() -> void:
	add_theme_constant_override("separation", 24)
	_columns.add_theme_constant_override("separation", 12)
	add_child(_columns)
	var faces := HBoxContainer.new()
	_front = FACE_PREVIEW.instantiate()
	_back = FACE_PREVIEW.instantiate()
	faces.add_child(_front)
	faces.add_child(_back)
	var right := VBoxContainer.new()
	right.add_child(faces)
	_fire.text = "Fire"
	_fire.pressed.connect(fire)
	right.add_child(_fire)
	add_child(right)


## Hands the view the kiln and the shrines' reading. The default selection is the first clay that
## isn't locked, and the first glaze and fuel.
func setup(new_kiln: Kiln, new_reading: AltarReading) -> void:
	kiln = new_kiln
	reading = new_reading
	var first_clay: Clay = kiln.roster.clays[0]
	for candidate in kiln.roster.clays:
		if kiln.clay_refusal(candidate, reading).is_empty():
			first_clay = candidate
			break
	_build_columns()
	select(first_clay, kiln.roster.glazes[0], kiln.roster.fuels[0])


func select(new_clay: Clay, new_glaze: Glaze, new_fuel: Fuel) -> void:
	clay = new_clay
	glaze = new_glaze
	fuel = new_fuel
	_refresh()


## Fires one tile from the selection, or nothing when the kiln refuses.
func fire() -> Array[Tile]:
	var tiles: Array[Tile] = []
	var tile := kiln.fire(clay, glaze, fuel, reading)
	if tile != null:
		tiles.append(tile)
		fired.emit(tiles)
	_refresh()
	return tiles


func button_for(item: GameData) -> Button:
	return _buttons.get(item)


func fire_button() -> Button:
	return _fire


func _build_columns() -> void:
	for child in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_add_column("Clay", kiln.roster.clays, func(item: GameData) -> void: select(item, glaze, fuel))
	_add_column("Glaze", kiln.roster.glazes, func(item: GameData) -> void: select(clay, item, fuel))
	_add_column("Fuel", kiln.roster.fuels, func(item: GameData) -> void: select(clay, glaze, item))


func _add_column(title: String, items: Array, choose: Callable) -> void:
	var column := VBoxContainer.new()
	var heading := Label.new()
	heading.text = title
	column.add_child(heading)
	var group := ButtonGroup.new()
	for item: GameData in items:
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(170, 0)
		button.pressed.connect(choose.bind(item))
		column.add_child(button)
		_buttons[item] = button
	_columns.add_child(column)


func _refresh() -> void:
	if kiln == null:
		return
	for item: GameData in _buttons:
		var button := _buttons[item]
		var refusal := ""
		if item is Clay:
			refusal = kiln.clay_refusal(item, reading)
		if refusal.is_empty() and kiln.stock.count(item) < 1:
			refusal = "Out of stock"
		button.text = "%s ×%d" % [_name_of(item), kiln.stock.count(item)]
		button.disabled = not refusal.is_empty()
		button.tooltip_text = refusal
		button.set_pressed_no_signal(item == clay or item == glaze or item == fuel)
	var tile := kiln.preview(clay, glaze, fuel)
	_front.show_face(tile, true)
	_back.show_face(tile, false)
	var fire_refusal := kiln.fire_refusal(clay, glaze, fuel, reading)
	_fire.disabled = not fire_refusal.is_empty()
	_fire.tooltip_text = fire_refusal


func _name_of(item: GameData) -> String:
	if item is Clay:
		return (item as Clay).clay_name
	if item is Glaze:
		return (item as Glaze).glaze_name
	return (item as Fuel).fuel_name
