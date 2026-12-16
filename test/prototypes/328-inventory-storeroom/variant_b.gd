extends Control
## PROTOTYPE (#328) -- B: tray. A hotbar along the bottom edge holds one slot per piece, with a
## count badge, and stays open while carrying, so the board is never covered. Hovering a slot
## raises a card above it with the criteria. Clicking a slot while carrying swaps: the held piece
## goes back and the new one is lifted. Returns fly into the piece's own slot. I folds the tray to
## a tab.

const Data := preload("res://data.gd")
const TRAY_POSITION := Vector2(150, 740)

var main: Control
var open := true
var hovered := ""
var slots := {}
var fold_tab: Button
var card: Control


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


func return_target(key: String) -> Vector2:
	if open and slots.has(key) and is_instance_valid(slots[key]):
		return slots[key].get_global_rect().get_center()
	if fold_tab:
		return fold_tab.get_global_rect().get_center()
	return TRAY_POSITION


func _pulse(key: String) -> void:
	var target: Control = slots.get(key) if open else fold_tab
	if target == null or not is_instance_valid(target):
		return
	target.modulate = Color(2, 2, 1)
	target.scale = Vector2(1.15, 1.15)
	var tween := create_tween().set_parallel()
	tween.tween_property(target, "modulate", Color.WHITE, 0.4)
	tween.tween_property(target, "scale", Vector2.ONE, 0.3)


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	slots.clear()
	fold_tab = null
	if not open:
		fold_tab = Button.new()
		var total := 0
		for key in Data.ORDER:
			total += main.storeroom.get(key, 0)
		fold_tab.text = "Storeroom ▴ %d   (I)" % total
		fold_tab.position = TRAY_POSITION + Vector2(0, 60)
		fold_tab.focus_mode = Control.FOCUS_NONE
		fold_tab.pressed.connect(toggle)
		add_child(fold_tab)
		return
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", Data.panel(Color(0.13, 0.11, 0.2, 0.95), 14))
	tray.position = TRAY_POSITION
	add_child(tray)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	tray.add_child(row)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	row.add_child(tabs)
	for tab in [["Storeroom", true], ["Cabinet", false], ["Pantry", false]]:
		var button := Button.new()
		button.text = tab[0]
		button.toggle_mode = true
		button.button_pressed = tab[1]
		button.disabled = not tab[1]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11)
		tabs.add_child(button)
	for key in Data.ORDER:
		row.add_child(_slot(key))
	_show_hover_card()


func _slot(key: String) -> Control:
	var refusal: String = main.lift_refusal(key)
	var carried: bool = not main.carry.is_empty() and main.carry.key == key
	var blocked := refusal != "" and refusal != "Already carrying"
	var slot := PanelContainer.new()
	var colour := Color(0.3, 0.26, 0.45) if carried else Color(0.2, 0.18, 0.3)
	var style := Data.panel(colour, 10)
	if carried:
		style.border_color = Color(1, 0.9, 0.5)
		style.set_border_width_all(2)
	slot.add_theme_stylebox_override("panel", style)
	slot.custom_minimum_size = Vector2(110, 84)
	slot.pivot_offset = Vector2(55, 42)
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	slot.mouse_entered.connect(func() -> void: _set_hovered(key))
	slot.mouse_exited.connect(func() -> void: _set_hovered(""))
	slot.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				if event.button_index == MOUSE_BUTTON_LEFT:
					_lift(key)
				elif event.button_index == MOUSE_BUTTON_RIGHT:
					main.cancel()
	)
	slots[key] = slot
	var stack := Control.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(stack)
	stack.add_child(Data.glyph(key, Vector2(90, 64), 14.0, blocked or main.storeroom[key] == 0))
	var badge := Data.label("%d" % main.storeroom.get(key, 0), 20, Color(1, 0.9, 0.5))
	badge.position = Vector2(68, 44)
	stack.add_child(badge)
	if blocked:
		var lock := Data.label("■", 14, Color(1, 0.5, 0.5))
		lock.position = Vector2(0, 0)
		stack.add_child(lock)
	return slot


func _set_hovered(key: String) -> void:
	if hovered == key:
		return
	hovered = key
	_show_hover_card()


func _show_hover_card() -> void:
	if card != null and is_instance_valid(card):
		card.queue_free()
	card = null
	if hovered == "" or not open:
		return
	var key := hovered
	var piece: Dictionary = Data.PIECES[key]
	var refusal: String = main.lift_refusal(key)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", Data.panel(Color(0.08, 0.07, 0.13, 0.95)))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var column := VBoxContainer.new()
	card.add_child(column)
	column.add_child(Data.label("%s  ×%d" % [piece.name, main.storeroom.get(key, 0)], 17))
	column.add_child(Data.label(piece.kind + " · " + piece.domain, 13, Color(0.7, 0.7, 0.8)))
	if key == "shrine":
		column.add_child(Data.label("Standing %d of %d capacity" % [main.placed_shrines(),
			main.shrine_capacity], 14))
	for criterion in piece.criteria:
		column.add_child(Data.label("• " + criterion, 14))
	if refusal != "":
		column.add_child(Data.label(refusal, 14, Color(1, 0.5, 0.5)))
	else:
		column.add_child(Data.label("Click to lift", 13, Color(0.6, 0.9, 0.6)))
	card.position = Vector2(TRAY_POSITION.x + 90 + Data.ORDER.find(key) * 120, TRAY_POSITION.y
		- 150)


func _lift(key: String) -> void:
	if not main.carry.is_empty():
		if main.carry.key == key:
			return
		main.cancel()
	main.lift_from_inventory(key)
