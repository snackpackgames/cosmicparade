extends Control
## PROTOTYPE (#221) -- throwaway. How should firing a tile at the Altar behave from the player's
## side? Three radically different flows on one mock realm, cycled with the bottom bar or the
## arrow keys:
##
##   A -- action ring + workbench: click the Altar for a ring (Summon, Fire, Lustre, Carry);
##        Fire and Lustre open one modal workbench with every slot visible at once.
##   B -- press or drag + step by step: a quick click opens the Altar, a drag carries it; the
##        grail walks clay, glaze, fuel in turn beside a single tile you turn over.
##   C -- select + catalogue: click selects the Altar like furniture and raises a context bar;
##        Fire shows every tile your stock and shrines can make, as a catalogue to pick from.
##
## Settled before this was built: Fire is clay + glaze + fuel -> one tile, immediate and
## deterministic, all consumed (#219); Lustre is its own action, free, on an unlustred bag tile
## (#218, #219); a clay is locked unless a shrine of each of its domains reaches the Altar (#220).
## The right column toggles those shrines so the locks can be watched changing.

signal state_changed

const Data := preload("res://data.gd")
const VARIANTS := [
	preload("res://variant_a.gd"),
	preload("res://variant_b.gd"),
	preload("res://variant_c.gd"),
]
const VARIANT_NAMES := [
	"A: Action ring + workbench",
	"B: Press or drag + step by step",
	"C: Select + catalogue",
]
const ALTAR_HOME := Vector2(520, 360)

var stock := {
	"ironstone": 2, "loam": 2, "riverbed": 1, "bog": 1,
	"cobalt": 2, "copper": 2, "iron": 1,
	"reed": 2, "pine": 2, "charcoal": 1,
}
var shrines := {"Mountain": 1, "Forest": 1, "Water": 0}
var bag: Array = [
	{"clay": "ironstone", "glaze": "copper", "atmosphere": "reduction", "lustre": ""},
	{"clay": "loam", "glaze": "cobalt", "atmosphere": "oxidation", "lustre": "verdant"},
]
var variant_index := 0
var variant: Control
var realm: Control
var altar: PanelContainer
var shrine_marks := {}
var bag_icon: Label
var bag_list: VBoxContainer
var stock_label: Label
var state_label: Label
var status_label: Label
var switcher_label: Label


func _ready() -> void:
	_build_realm()
	_build_side_column()
	_build_switcher()
	_show_variant(0)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT:
			_show_variant(variant_index - 1)
		elif event.keycode == KEY_RIGHT:
			_show_variant(variant_index + 1)


## Called by variants. Consumes one clay, one glaze and one fuel; the tile lands in the bag now.
func fire(clay_id: String, glaze_id: String, fuel_id: String, from_position: Vector2) -> void:
	for id: String in [clay_id, glaze_id, fuel_id]:
		stock[id] -= 1
	var tile := {
		"clay": clay_id,
		"glaze": glaze_id,
		"atmosphere": Data.atmosphere_of(fuel_id),
		"lustre": "",
	}
	bag.append(tile)
	var colour: Color = Data.tile_faces(tile)["front"]["colour"]
	_fly_to_bag(from_position, colour)
	set_status("Fired %s. It is in the bag." % Data.tile_name(tile))
	_refresh()


## Called by variants. Lustre is free in M3 and permanent (#218, #219).
func lustre(bag_index: int, lustre_id: String, from_position: Vector2) -> void:
	bag[bag_index]["lustre"] = lustre_id
	_fly_to_bag(from_position, Data.GOLD)
	set_status("Lustred %s. Permanent." % Data.tile_name(bag[bag_index]))
	_refresh()


func set_status(text: String) -> void:
	status_label.text = text


func available(id: String) -> bool:
	return stock.get(id, 0) > 0


func altar_centre() -> Vector2:
	return altar.global_position + altar.size / 2


func unlustred_indices() -> Array:
	var result := []
	for index in bag.size():
		if bag[index]["lustre"] == "":
			result.append(index)
	return result


func _build_realm() -> void:
	realm = Control.new()
	realm.position = Vector2.ZERO
	realm.size = Vector2(1180, 900)
	realm.clip_contents = true
	add_child(realm)
	var sky := ColorRect.new()
	sky.color = Color(0.06, 0.05, 0.14)
	sky.size = realm.size
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	realm.add_child(sky)
	var hint := Data.label(realm, "Mock realm: the Altar, with the shrines whose influence reaches "
			+ "it around it. Toggle shrines on the right.", 14, Data.MUTED)
	hint.position = Vector2(20, 14)
	hint.size = Vector2(900, 20)
	var offsets := {
		"Mountain": Vector2(-230, -150), "Forest": Vector2(230, -130), "Water": Vector2(0, 220)
	}
	for domain: String in offsets:
		var mark := Data.panel(Data.DOMAIN_COLOURS[domain].darkened(0.5), 40)
		mark.position = ALTAR_HOME + offsets[domain]
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Data.label(mark, "%s\nshrine" % domain, 13).autowrap_mode = TextServer.AUTOWRAP_OFF
		realm.add_child(mark)
		shrine_marks[domain] = mark
	altar = Data.panel(Color(0.32, 0.26, 0.42), 14)
	altar.custom_minimum_size = Vector2(150, 110)
	altar.position = ALTAR_HOME
	altar.mouse_filter = Control.MOUSE_FILTER_STOP
	altar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var altar_text := Data.label(altar, "ALTAR\nthe great grail", 18)
	altar_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	altar_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	altar_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	altar.gui_input.connect(func(event: InputEvent) -> void: variant.on_altar_input(event))
	realm.add_child(altar)
	status_label = Data.label(realm, "", 16, Data.GOLD)
	status_label.position = Vector2(20, 790)
	status_label.size = Vector2(1140, 30)


func _build_side_column() -> void:
	var side := Data.panel(Color(0.1, 0.1, 0.13), 0)
	side.position = Vector2(1180, 0)
	side.size = Vector2(420, 900)
	add_child(side)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	side.add_child(box)
	Data.label(box, "Shrines reaching the Altar", 17)
	for domain: String in shrines:
		var check := CheckBox.new()
		check.text = domain
		check.button_pressed = shrines[domain] > 0
		check.toggled.connect(func(on: bool) -> void:
			shrines[domain] = 1 if on else 0
			_refresh())
		box.add_child(check)
	Data.label(box, "Material stock", 17)
	stock_label = Data.label(box, "", 13, Data.MUTED)
	bag_icon = Data.label(box, "", 20, Data.GOLD)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 260)
	box.add_child(scroll)
	bag_list = VBoxContainer.new()
	bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(bag_list)
	Data.label(box, "State", 17)
	state_label = Data.label(box, "", 12, Data.MUTED)


func _build_switcher() -> void:
	var pill := Data.panel(Color(0.95, 0.95, 0.95), 22)
	pill.position = Vector2(300, 836)
	pill.custom_minimum_size = Vector2(580, 0)
	add_child(pill)
	var row := HBoxContainer.new()
	pill.add_child(row)
	var back := Button.new()
	back.text = "  ←  "
	back.pressed.connect(func() -> void: _show_variant(variant_index - 1))
	row.add_child(back)
	switcher_label = Label.new()
	switcher_label.add_theme_color_override("font_color", Color.BLACK)
	switcher_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	switcher_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(switcher_label)
	var forward := Button.new()
	forward.text = "  →  "
	forward.pressed.connect(func() -> void: _show_variant(variant_index + 1))
	row.add_child(forward)


func _show_variant(index: int) -> void:
	variant_index = wrapi(index, 0, VARIANTS.size())
	if variant:
		variant.queue_free()
	altar.position = ALTAR_HOME
	variant = VARIANTS[variant_index].new()
	variant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	variant.size = realm.size
	realm.add_child(variant)
	variant.setup(self)
	switcher_label.text = "PROTOTYPE  ·  " + VARIANT_NAMES[variant_index]
	set_status("Click the Altar.")
	if stock_label:
		_refresh()


func _refresh() -> void:
	for domain: String in shrine_marks:
		shrine_marks[domain].visible = shrines[domain] > 0
	var lines := PackedStringArray()
	for group: Dictionary in [Data.CLAYS, Data.GLAZES, Data.FUELS]:
		var parts := PackedStringArray()
		for id: String in group:
			parts.append("%s ×%d" % [group[id]["name"], stock[id]])
		lines.append(", ".join(parts))
	stock_label.text = "\n".join(lines)
	bag_icon.text = "▣ Bag: %d tiles" % bag.size()
	for child in bag_list.get_children():
		child.queue_free()
	for tile: Dictionary in bag:
		var colour: Color = Data.GOLD if tile["lustre"] != "" else Color.WHITE
		Data.label(bag_list, "• " + Data.tile_name(tile), 13, colour)
	state_label.text = "variant=%s\nshrines=%s\nbag=%s" % [variant_index, shrines, bag]
	state_changed.emit()


func _fly_to_bag(from_position: Vector2, colour: Color) -> void:
	var chip := ColorRect.new()
	chip.color = colour
	chip.size = Vector2(56, 56)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(chip)
	chip.global_position = from_position - chip.size / 2
	var tween := create_tween()
	tween.tween_property(chip, "global_position", bag_icon.global_position, 0.7) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(chip, "scale", Vector2(0.35, 0.35), 0.7)
	tween.tween_callback(chip.queue_free)
	var pulse := create_tween()
	pulse.tween_interval(0.7)
	pulse.tween_property(bag_icon, "scale", Vector2(1.15, 1.15), 0.1)
	pulse.tween_property(bag_icon, "scale", Vector2.ONE, 0.15)
