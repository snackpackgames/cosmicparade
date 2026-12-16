extends Control
## PROTOTYPE (#328) -- C: drawer. A list down the right edge, one row per piece with its count.
## Clicking a row expands it in place to show the criteria and a Lift button. While carrying, the
## drawer folds to a rail that names the held piece and how to end the carry (place, stow, cancel,
## turn), with every count as a small chip. Returns fly to the rail or the drawer's header.

const Data := preload("res://data.gd")
const DRAWER := Rect2(820, 50, 350, 680)
const RAIL := Rect2(990, 50, 180, 520)

var main: Control
var embedded := false
var open := true
var expanded := "stool"
var header: Control
var chips := {}


func _ready() -> void:
	main.state_changed.connect(_rebuild)
	main.arrived.connect(_pulse)
	_rebuild()


func toggle() -> void:
	open = not open
	_rebuild()


func is_open() -> bool:
	return open


func blocks_board() -> bool:
	return false


func on_carry_started() -> void:
	open = true


func return_target(key: String) -> Vector2:
	if chips.has(key) and is_instance_valid(chips[key]):
		return chips[key].get_global_rect().get_center()
	if header != null and is_instance_valid(header):
		return header.get_global_rect().get_center()
	return DRAWER.position


func _pulse(key: String) -> void:
	var target: Control = chips.get(key, header)
	if target == null or not is_instance_valid(target):
		return
	target.modulate = Color(2, 2, 1)
	create_tween().tween_property(target, "modulate", Color.WHITE, 0.4)


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	chips.clear()
	header = null
	if not open:
		_handle()
	elif main.carry.is_empty():
		_drawer()
	else:
		_rail()


func _handle() -> void:
	var button := Button.new()
	var total := 0
	for key in Data.ORDER:
		total += main.storeroom.get(key, 0)
	button.text = "◂ Storeroom %d (I)" % total
	button.position = Vector2(DRAWER.end.x - 170, DRAWER.position.y)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(toggle)
	add_child(button)
	header = button


func _drawer() -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Data.panel(Color(0.13, 0.11, 0.2, 0.96), 12))
	frame.position = DRAWER.position
	frame.custom_minimum_size = DRAWER.size
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	frame.add_child(column)
	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	header = tabs
	for tab in [["Storeroom", true], ["Cabinet", false], ["Pantry", false]]:
		var button := Button.new()
		button.text = tab[0]
		button.toggle_mode = true
		button.button_pressed = tab[1]
		button.disabled = not tab[1]
		button.focus_mode = Control.FOCUS_NONE
		tabs.add_child(button)
	if not embedded:
		var close := Button.new()
		close.text = "▸"
		close.focus_mode = Control.FOCUS_NONE
		close.pressed.connect(toggle)
		tabs.add_child(close)
	for key in Data.ORDER:
		column.add_child(_row(key))


func _row(key: String) -> Control:
	var piece: Dictionary = Data.PIECES[key]
	var refusal: String = main.lift_refusal(key)
	var row := PanelContainer.new()
	var colour := Color(0.22, 0.19, 0.32) if key == expanded else Color(0.17, 0.15, 0.25)
	row.add_theme_stylebox_override("panel", Data.panel(colour, 6))
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				expanded = "" if expanded == key else key
				_rebuild()
	)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(line)
	line.add_child(Data.glyph(key, Vector2(70, 44), 10.0, refusal != ""))
	line.add_child(Data.label(piece.name, 17))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(spacer)
	var count := Data.label("%d" % main.storeroom.get(key, 0), 20, Color(1, 0.9, 0.5))
	line.add_child(count)
	chips[key] = count
	if key == "shrine":
		var capacity := "%d/%d standing" % [main.placed_shrines(), main.shrine_capacity]
		column.add_child(Data.label("      " + capacity, 13, Color(0.7, 0.7, 0.8)))
	if key != expanded:
		if refusal != "":
			column.add_child(Data.label("      " + refusal, 13, Color(1, 0.5, 0.5)))
		return row
	column.add_child(Data.label(piece.kind + " · " + piece.domain, 13, Color(0.7, 0.7, 0.8)))
	if piece.criteria.is_empty():
		column.add_child(Data.label("Anywhere clear", 14))
	for criterion in piece.criteria:
		column.add_child(Data.label("• " + criterion, 14))
	var lift := Button.new()
	lift.text = "Lift" if refusal == "" else refusal
	lift.disabled = refusal != ""
	lift.focus_mode = Control.FOCUS_NONE
	lift.pressed.connect(func() -> void: main.lift_from_inventory(key))
	column.add_child(lift)
	return row


func _rail() -> void:
	var key: String = main.carry.key
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Data.panel(Color(0.13, 0.11, 0.2, 0.96), 12))
	frame.position = RAIL.position
	frame.custom_minimum_size = RAIL.size
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	frame.add_child(column)
	header = column
	column.add_child(Data.label("CARRYING", 12, Color(0.7, 0.7, 0.8)))
	column.add_child(Data.glyph(key, Vector2(160, 80), 16.0))
	column.add_child(Data.label(Data.PIECES[key].name, 17))
	var source := "from the Storeroom" if main.carry.origin.is_empty() else "from the board"
	column.add_child(Data.label(source, 13, Color(0.7, 0.7, 0.8)))
	for hint in ["Click  place", "X  stow", "RMB/Esc  cancel", "R  turn"]:
		column.add_child(Data.label(hint, 14))
	var stow := Button.new()
	stow.text = "Stow (X)"
	stow.focus_mode = Control.FOCUS_NONE
	stow.pressed.connect(main.stow)
	column.add_child(stow)
	column.add_child(Data.label("Storeroom", 12, Color(0.7, 0.7, 0.8)))
	var grid := GridContainer.new()
	grid.columns = 2
	column.add_child(grid)
	for other in Data.ORDER:
		var chip := HBoxContainer.new()
		chip.add_child(Data.glyph(other, Vector2(40, 30), 7.0, main.storeroom[other] == 0))
		chip.add_child(Data.label("%d" % main.storeroom.get(other, 0), 16, Color(1, 0.9, 0.5)))
		grid.add_child(chip)
		chips[other] = chip
