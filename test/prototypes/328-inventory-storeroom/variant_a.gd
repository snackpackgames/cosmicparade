extends Control
## PROTOTYPE (#328) -- A: full-screen menu. A HUD button opens a modal Inventory over a dimmed
## board: a tab row (Storeroom, with Cabinet and Pantry shown as later tabs), a grid of cards with
## a count each, and a detail pane with the criteria and a Lift button. Lifting closes the menu, so
## the carry happens on a clear board. Returns fly to the HUD button.

signal opened
signal closed

const Data := preload("res://data.gd")

var main: Control
var open := false
var selected := "stool"
var hud_button: Button
var menu: Control


func _ready() -> void:
	main.state_changed.connect(_rebuild)
	main.arrived.connect(_pulse)
	_rebuild()


func toggle() -> void:
	open = not open
	_rebuild()
	if open:
		opened.emit()
	else:
		closed.emit()


func is_open() -> bool:
	return open


func blocks_board() -> bool:
	return open


func return_target(_key: String) -> Vector2:
	return hud_button.get_global_rect().get_center() if hud_button else Vector2(90, 820)


func _pulse(_key: String) -> void:
	if hud_button == null:
		return
	hud_button.modulate = Color(2, 2, 1)
	create_tween().tween_property(hud_button, "modulate", Color.WHITE, 0.4)


func _total() -> int:
	var total := 0
	for key in Data.ORDER:
		total += main.storeroom.get(key, 0)
	return total


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	hud_button = Button.new()
	hud_button.text = "Inventory (I) · %d" % _total()
	hud_button.position = Vector2(16, 800)
	hud_button.custom_minimum_size = Vector2(170, 44)
	hud_button.focus_mode = Control.FOCUS_NONE
	hud_button.pressed.connect(toggle)
	add_child(hud_button)
	if open:
		_build_menu()


func _build_menu() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.6)
	backdrop.size = size
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Data.panel(Color(0.13, 0.11, 0.2), 12))
	frame.position = Vector2(120, 90)
	frame.custom_minimum_size = Vector2(940, 640)
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)
	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	for tab in [["Storeroom", true], ["Cabinet · later", false], ["Pantry · later", false]]:
		var button := Button.new()
		button.text = tab[0]
		button.toggle_mode = true
		button.button_pressed = tab[1]
		button.disabled = not tab[1]
		button.focus_mode = Control.FOCUS_NONE
		tabs.add_child(button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	var close := Button.new()
	close.text = "Close (I / Esc)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle)
	tabs.add_child(close)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	for key in Data.ORDER:
		grid.add_child(_card(key))
	body.add_child(_detail(selected))


func _card(key: String) -> Control:
	var refusal: String = main.lift_refusal(key)
	var card := PanelContainer.new()
	var colour := Color(0.24, 0.2, 0.34) if key == selected else Color(0.18, 0.16, 0.26)
	card.add_theme_stylebox_override("panel", Data.panel(colour))
	card.custom_minimum_size = Vector2(240, 200)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				selected = key
				if event.double_click:
					_lift(key)
				else:
					_rebuild()
	)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	column.add_child(Data.glyph(key, Vector2(220, 100), 22.0, refusal != ""))
	var name_row := HBoxContainer.new()
	column.add_child(name_row)
	name_row.add_child(Data.label(Data.PIECES[key].name, 18))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(spacer)
	name_row.add_child(Data.label("×%d" % main.storeroom.get(key, 0), 22, Color(1, 0.9, 0.5)))
	column.add_child(Data.label(Data.PIECES[key].kind, 13, Color(0.7, 0.7, 0.8)))
	if refusal != "":
		column.add_child(Data.label(refusal, 13, Color(1, 0.5, 0.5)))
	return card


func _detail(key: String) -> Control:
	var piece: Dictionary = Data.PIECES[key]
	var refusal: String = main.lift_refusal(key)
	var pane := PanelContainer.new()
	pane.add_theme_stylebox_override("panel", Data.panel(Color(0.09, 0.08, 0.15)))
	pane.custom_minimum_size = Vector2(380, 560)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	pane.add_child(column)
	column.add_child(Data.glyph(key, Vector2(360, 180), 40.0, refusal != ""))
	column.add_child(Data.label(piece.name, 24))
	column.add_child(Data.label("%s · %s" % [piece.kind, piece.domain], 14, Color(0.7, 0.7, 0.8)))
	column.add_child(Data.label("In the Storeroom: %d" % main.storeroom.get(key, 0), 16))
	if key == "shrine":
		column.add_child(Data.label("Standing: %d of %d capacity" % [main.placed_shrines(),
			main.shrine_capacity], 16))
	column.add_child(Data.label("Placement", 14, Color(0.7, 0.7, 0.8)))
	if piece.criteria.is_empty():
		column.add_child(Data.label("  Anywhere clear", 15))
	for criterion in piece.criteria:
		column.add_child(Data.label("  • " + criterion, 15))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var lift := Button.new()
	lift.text = "Lift" if refusal == "" else refusal
	lift.disabled = refusal != ""
	lift.custom_minimum_size = Vector2(0, 48)
	lift.focus_mode = Control.FOCUS_NONE
	lift.pressed.connect(func() -> void: _lift(key))
	column.add_child(lift)
	return pane


func _lift(key: String) -> void:
	if main.lift_refusal(key) != "":
		_rebuild()
		return
	open = false
	closed.emit()
	main.lift_from_inventory(key)
