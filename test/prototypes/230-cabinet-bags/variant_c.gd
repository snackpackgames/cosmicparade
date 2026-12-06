extends Control
## PROTOTYPE (#230) -- C: controller list. One bag at a time, switched with Q/E (or the shoulder
## buttons); every cabinet stack is one row. Up/down moves between rows, right adds a copy, left
## removes one. T marks the bag to travel, R renames it, N makes a new bag. Nothing needs a mouse.

const Data := preload("res://data.gd")

var main: Control
var focus_row := 0
var renaming := false
var rows: Array = []


func _ready() -> void:
	main.state_changed.connect(_rebuild)


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	rows.clear()
	var bag: Dictionary = main.bags[main.selected_bag]
	var info: Dictionary = main.status(bag)
	var frame := VBoxContainer.new()
	frame.position = Vector2(140, 16)
	frame.size = Vector2(900, 800)
	frame.add_theme_constant_override("separation", 8)
	add_child(frame)
	var head := Data.panel(Color(0.16, 0.14, 0.22), 12)
	frame.add_child(head)
	var head_box := VBoxContainer.new()
	head.add_child(head_box)
	var carousel := HBoxContainer.new()
	head_box.add_child(carousel)
	Data.label(carousel, "◀ Q   ", 16, Data.MUTED)
	if renaming:
		var field := LineEdit.new()
		field.text = bag["name"]
		field.custom_minimum_size = Vector2(300, 0)
		field.text_submitted.connect(func(text: String) -> void:
			renaming = false
			main.rename(main.selected_bag, text))
		carousel.add_child(field)
		field.call_deferred("grab_focus")
		field.call_deferred("select_all")
	else:
		var title := Data.label(carousel, bag["name"], 24)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Data.label(carousel, "   %d of %d   E ▶" % [main.selected_bag + 1, main.bags.size()], 16,
			Data.MUTED)
	var meter_line := HBoxContainer.new()
	head_box.add_child(meter_line)
	var pips := ""
	for i in Data.MAX_SIZE:
		pips += "■" if i < info["owned"] else ("□" if i < Data.MIN_SIZE else "·")
	Data.label(meter_line, pips + "   %d of %d–%d   " % [info["owned"], Data.MIN_SIZE,
			Data.MAX_SIZE], 16)
	Data.status_chip(meter_line, info)
	var travel_text := "✈ Travelling" if bag["travelling"] else "Not travelling"
	var refusal: String = main.travel_refusal(bag)
	if refusal != "" and not bag["travelling"]:
		travel_text += " (%s)" % refusal
	Data.label(head_box, "%s · shortlist %d/%d" % [travel_text, main.travelling_count(),
			Data.SHORTLIST], 14, Data.GOLD if bag["travelling"] else Data.MUTED)
	Data.label(head_box, "↑↓ move · → add · ← remove · Q/E bag · T travel · R rename · N new",
			12, Data.MUTED)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(900, 600)
	frame.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var keys: Array = main.cabinet.keys()
	for tile_key: String in bag["entries"]:
		if not tile_key in keys:
			keys.append(tile_key)
	keys.sort()
	for tile_key: String in keys:
		_row(list, bag, tile_key)
	if not renaming and not rows.is_empty():
		focus_row = clampi(focus_row, 0, rows.size() - 1)
		rows[focus_row].call_deferred("grab_focus")


func _row(list: Node, bag: Dictionary, tile_key: String) -> void:
	var owned: int = main.cabinet.get(tile_key, 0)
	var listed: int = bag["entries"].get(tile_key, 0)
	if owned <= 0 and listed <= 0:
		return
	var row := Button.new()
	row.custom_minimum_size = Vector2(880, 46)
	row.focus_neighbor_left = NodePath(".")
	row.focus_neighbor_right = NodePath(".")
	var index := rows.size()
	row.focus_entered.connect(func() -> void: focus_row = index)
	row.gui_input.connect(_on_row_input.bind(tile_key))
	list.add_child(row)
	rows.append(row)
	var line := HBoxContainer.new()
	line.position = Vector2(8, 5)
	line.size = Vector2(864, 36)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	line.add_child(Data.swatch(tile_key, 36))
	var name := Data.label(line, "  " + Data.name_of(tile_key), 15)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var used: int = main.copies_of_base(bag, tile_key)
	var cap := ""
	for i in Data.COPY_CAP:
		cap += "●" if i < used else "○"
	Data.label(line, "cap %s   " % cap, 14, Data.MUTED)
	var colour := Data.STATUS_COLOURS["short"] if listed > owned else Color.WHITE
	Data.label(line, "in bag %d / owned %d" % [listed, owned], 15, colour)
	var refusal: String = main.add_refusal(bag, tile_key)
	if refusal != "":
		row.tooltip_text = refusal


func _on_row_input(event: InputEvent, tile_key: String) -> void:
	if event.is_action_pressed("ui_right"):
		main.add(main.selected_bag, tile_key)
		accept_event()
	elif event.is_action_pressed("ui_left"):
		main.remove(main.selected_bag, tile_key)
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if renaming:
		return
	var pad := event as InputEventJoypadButton
	var key := event as InputEventKey
	var code := -1
	if key and key.pressed and not key.echo:
		code = key.keycode
	elif pad and pad.pressed:
		code = {JOY_BUTTON_LEFT_SHOULDER: KEY_Q, JOY_BUTTON_RIGHT_SHOULDER: KEY_E,
				JOY_BUTTON_Y: KEY_T, JOY_BUTTON_X: KEY_R}.get(pad.button_index, -1)
	match code:
		KEY_Q:
			main.select(wrapi(main.selected_bag - 1, 0, main.bags.size()))
		KEY_E:
			main.select(wrapi(main.selected_bag + 1, 0, main.bags.size()))
		KEY_T:
			main.toggle_travel(main.selected_bag)
		KEY_R:
			renaming = true
			_rebuild()
		KEY_N:
			main.new_bag()


func capture_step() -> void:
	main.select(2)
