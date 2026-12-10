class_name Workbench
extends Control
## The Altar's workbench, opened from its ring. It is handed the kiln and a fresh reading of the
## shrines each time it opens. Fire makes tiles through the kiln; Lustre gives one a summoned
## spirit's lustre through the spirit circle.
## https://github.com/snackpackgames/cosmicparade/issues/240
## https://github.com/snackpackgames/cosmicparade/issues/241
## https://github.com/snackpackgames/cosmicparade/issues/278

signal fired(tiles: Array[Tile])
signal closed

const TAB_LABELS := {&"fire": "Fire", &"lustre": "Lustre"}
const FIRE_VIEW_LABELS := {&"slots": "Slots", &"catalogue": "Catalogue"}

## Which Fire view shows, kept across openings for the session.
var fire_view: StringName = &"slots"

var _kiln: Kiln
var _circle: SpiritCircle
var _reading: AltarReading
var _tab: StringName = &"fire"
var _tab_buttons: Dictionary[StringName, Button] = {}
var _body := VBoxContainer.new()
var _slots: FireSlots
var _catalogue: FireCatalogue
var _lustre: LustreBench


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.7)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.14, 0.98)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	for tab: StringName in TAB_LABELS:
		var button := Button.new()
		button.text = TAB_LABELS[tab]
		button.toggle_mode = true
		button.pressed.connect(_show_tab.bind(tab))
		header.add_child(button)
		_tab_buttons[tab] = button
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)
	layout.add_child(_body)


## Opens on `tab` with this opening's reading. The reading is never kept past a close, so a shrine
## placed or emptied since the last opening shows.
## `circle` names who may lustre; the Fire tab never reads it, so it may be left out there.
func open(kiln: Kiln, reading: AltarReading, tab: StringName, circle: SpiritCircle = null) -> void:
	_kiln = kiln
	_circle = circle
	_reading = reading
	visible = true
	_show_tab(tab)


func close() -> void:
	if not visible:
		return
	visible = false
	_clear_body()
	closed.emit()


func is_open() -> bool:
	return visible


func current_tab() -> StringName:
	return _tab


## The slot columns, while the Fire tab shows them; null otherwise.
func fire_slots() -> FireSlots:
	return _slots


## The catalogue, while the Fire tab shows it; null otherwise.
func fire_catalogue() -> FireCatalogue:
	return _catalogue


## The Lustre tab's bench, while it shows; null otherwise.
func lustre_bench() -> LustreBench:
	return _lustre


## Redraws the open tab from the kiln as it stands now, for a change made from outside the
## workbench, such as a debug refill, a bond raise or a summon.
func refresh() -> void:
	if visible:
		_show_tab(_tab)


## Switches the Fire tab between its two views and remembers the choice for the next opening.
func show_fire_view(view: StringName) -> void:
	fire_view = view
	if visible and _tab == &"fire":
		_show_tab(&"fire")


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("realm_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _show_tab(tab: StringName) -> void:
	_tab = tab
	for each: StringName in _tab_buttons:
		_tab_buttons[each].set_pressed_no_signal(each == tab)
	_clear_body()
	if tab == &"fire":
		_show_fire()
	elif tab == &"lustre":
		_show_lustre()


func _show_lustre() -> void:
	_lustre = LustreBench.new()
	_body.add_child(_lustre)
	_lustre.setup(_kiln, _circle)
	_focus_first(_lustre)


func _show_fire() -> void:
	var toggle := HBoxContainer.new()
	var group := ButtonGroup.new()
	for view: StringName in FIRE_VIEW_LABELS:
		var button := Button.new()
		button.text = FIRE_VIEW_LABELS[view]
		button.toggle_mode = true
		button.button_group = group
		button.set_pressed_no_signal(view == fire_view)
		button.pressed.connect(show_fire_view.bind(view))
		toggle.add_child(button)
	_body.add_child(toggle)
	var view_node: Control
	if fire_view == &"catalogue":
		_catalogue = FireCatalogue.new()
		_body.add_child(_catalogue)
		_catalogue.setup(_kiln, _reading)
		_catalogue.fired.connect(fired.emit)
		view_node = _catalogue
	else:
		_slots = FireSlots.new()
		_body.add_child(_slots)
		_slots.setup(_kiln, _reading)
		_slots.fired.connect(fired.emit)
		view_node = _slots
	_focus_first(view_node)


func _clear_body() -> void:
	_slots = null
	_catalogue = null
	_lustre = null
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


func _focus_first(root: Node) -> void:
	for child in root.find_children("*", "Button", true, false):
		var button := child as Button
		if not button.disabled:
			button.grab_focus()
			return
