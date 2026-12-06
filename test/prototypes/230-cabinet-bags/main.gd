extends Control
## PROTOTYPE (#230) -- throwaway. What should the cabinet and bag screens look like? Reached from
## the Mooring's Bags action (#225). Three radically different layouts over one in-memory cabinet,
## cycled with the bottom bar or the [ and ] keys:
##
##   A -- split editor: bags down the left, the cabinet as a filterable grid in the middle, the
##        open bag's contents on the right. Click a cabinet tile to add it.
##   B -- deckboxes, then shelves: an overview of bags as boxes, with travel toggles. Opening one
##        shows the cabinet as shelves, clay by glaze, each cell with its own + and -.
##   C -- controller list: one bag at a time (Q/E to switch), every stack as one row. Up/down
##        moves, left/right removes/adds, T marks the bag to travel, R renames it.
##
## Settled before this was built:
##   - The cabinet holds every owned tile as a count per composition, and a bag lists cabinet
##     tiles (#223).
##   - A bag has 12-20 tiles and a copy cap of 3 that ignores lustre. Below the minimum, counting
##     owned tiles, it is invalid. A short bag plays with what you own. A shortlist of 3 travels
##     (#224, #227).
##   - The roster is #227's.
## The right column shows the whole state, and its buttons lustre or fire a tile so the short
## and invalid states can be watched arriving.

signal state_changed

const Data := preload("res://data.gd")
const VARIANTS := [
	preload("res://variant_a.gd"),
	preload("res://variant_b.gd"),
	preload("res://variant_c.gd"),
	preload("res://variant_d.gd"),
]
const VARIANT_NAMES := [
	"A: Split editor",
	"B: Deckboxes, then shelves",
	"C: Controller list",
	"D: Deckboxes, split editor, shelves",
]

var cabinet := {}
var bags: Array = []
var selected_bag := 0
var notice := ""
var variant_index := 0
var variant: Control
var state_label: Label
var notice_label: Label
var switcher_label: Label


func _ready() -> void:
	_seed()
	_build_side_column()
	_build_switcher()
	state_changed.connect(_refresh_side)
	_show_variant(3)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_capture(args[0])


func _seed() -> void:
	var counts := {
		Data.key("moss", "copper", "oxidation"): 3,
		Data.key("moss", "copper", "reduction"): 2,
		Data.key("moss", "iron", "oxidation"): 4,
		Data.key("moss", "iron", "reduction"): 1,
		Data.key("moss", "cobalt", "oxidation"): 3,
		Data.key("moss", "iron", "oxidation", "sap"): 1,
		Data.key("cinder", "copper", "reduction"): 3,
		Data.key("cinder", "iron", "oxidation"): 2,
		Data.key("cinder", "cobalt", "oxidation"): 3,
		Data.key("cinder", "cobalt", "reduction"): 2,
		Data.key("ashwood", "copper", "oxidation"): 2,
		Data.key("ashwood", "iron", "reduction"): 1,
		Data.key("ashwood", "cobalt", "reduction"): 2,
		Data.key("ashwood", "cobalt", "reduction", "grove"): 1,
	}
	cabinet = counts
	bags = [
		{"name": "Forest roots", "travelling": true, "entries": {
			Data.key("moss", "copper", "oxidation"): 3,
			Data.key("moss", "iron", "oxidation"): 2,
			Data.key("moss", "iron", "oxidation", "sap"): 1,
			Data.key("moss", "cobalt", "oxidation"): 3,
			Data.key("ashwood", "copper", "oxidation"): 2,
			Data.key("moss", "copper", "reduction"): 2,
		}},
		{"name": "Ember rush", "travelling": true, "entries": {
			Data.key("cinder", "copper", "reduction"): 3,
			Data.key("cinder", "cobalt", "oxidation"): 3,
			Data.key("cinder", "cobalt", "reduction"): 3,
			Data.key("cinder", "iron", "oxidation"): 2,
			Data.key("ashwood", "cobalt", "reduction"): 2,
		}},
		{"name": "Half-built", "travelling": false, "entries": {
			Data.key("ashwood", "iron", "reduction"): 1,
			Data.key("ashwood", "cobalt", "reduction", "grove"): 1,
			Data.key("moss", "iron", "reduction"): 1,
			Data.key("cinder", "iron", "oxidation"): 2,
		}},
	]


# --- rules -----------------------------------------------------------------------------------


func listed(bag: Dictionary) -> int:
	var total := 0
	for tile_key: String in bag["entries"]:
		total += bag["entries"][tile_key]
	return total


func owned_in(bag: Dictionary) -> int:
	var total := 0
	for tile_key: String in bag["entries"]:
		total += mini(bag["entries"][tile_key], cabinet.get(tile_key, 0))
	return total


func copies_of_base(bag: Dictionary, tile_key: String) -> int:
	var total := 0
	for other: String in bag["entries"]:
		if Data.base(other) == Data.base(tile_key):
			total += bag["entries"][other]
	return total


## ready, short (lists more than owned but still at the minimum), or invalid (below it).
func status(bag: Dictionary) -> Dictionary:
	var missing := {}
	for tile_key: String in bag["entries"]:
		var gap: int = bag["entries"][tile_key] - cabinet.get(tile_key, 0)
		if gap > 0:
			missing[tile_key] = gap
	var owned := owned_in(bag)
	var state := "ready"
	if owned < Data.MIN_SIZE:
		state = "invalid"
	elif not missing.is_empty():
		state = "short"
	return {"state": state, "owned": owned, "listed": listed(bag), "missing": missing}


## Why `tile_key` can't go into the bag, or "" if it can.
func add_refusal(bag: Dictionary, tile_key: String) -> String:
	if listed(bag) >= Data.MAX_SIZE:
		return "Bag is full (%d)" % Data.MAX_SIZE
	if copies_of_base(bag, tile_key) >= Data.COPY_CAP:
		return "Copy cap: %d of this tile, lustred or not" % Data.COPY_CAP
	if bag["entries"].get(tile_key, 0) >= cabinet.get(tile_key, 0):
		return "No more in the cabinet"
	return ""


func add(bag_index: int, tile_key: String) -> void:
	var bag: Dictionary = bags[bag_index]
	notice = add_refusal(bag, tile_key)
	if notice == "":
		bag["entries"][tile_key] = bag["entries"].get(tile_key, 0) + 1
	state_changed.emit()


func remove(bag_index: int, tile_key: String) -> void:
	var bag: Dictionary = bags[bag_index]
	notice = ""
	if bag["entries"].get(tile_key, 0) > 0:
		bag["entries"][tile_key] -= 1
		if bag["entries"][tile_key] == 0:
			bag["entries"].erase(tile_key)
	state_changed.emit()


func travelling_count() -> int:
	var total := 0
	for bag: Dictionary in bags:
		if bag["travelling"]:
			total += 1
	return total


func travel_refusal(bag: Dictionary) -> String:
	if bag["travelling"]:
		return ""
	if status(bag)["state"] == "invalid":
		return "Below %d tiles, so it can't travel" % Data.MIN_SIZE
	if travelling_count() >= Data.SHORTLIST:
		return "Shortlist is full (%d)" % Data.SHORTLIST
	return ""


func toggle_travel(bag_index: int) -> void:
	var bag: Dictionary = bags[bag_index]
	notice = travel_refusal(bag)
	if notice == "":
		bag["travelling"] = not bag["travelling"]
	state_changed.emit()


func rename(bag_index: int, new_name: String) -> void:
	if new_name.strip_edges() != "":
		bags[bag_index]["name"] = new_name.strip_edges()
	notice = ""
	state_changed.emit()


func new_bag() -> void:
	bags.append({"name": "Bag %d" % (bags.size() + 1), "travelling": false, "entries": {}})
	selected_bag = bags.size() - 1
	notice = ""
	state_changed.emit()


func select(bag_index: int) -> void:
	selected_bag = bag_index
	notice = ""
	state_changed.emit()


## Lustres one copy of the first unlustred stack the selected bag lists: the cabinet loses one
## of that stack, so the bag goes short (or invalid) without being edited.
func lustre_one() -> void:
	for tile_key: String in bags[selected_bag]["entries"]:
		var tile := Data.parts(tile_key)
		if tile["lustre"] == "" and cabinet.get(tile_key, 0) > 0:
			cabinet[tile_key] -= 1
			var lustred := Data.key(tile["clay"], tile["glaze"], tile["atmosphere"], "sap")
			cabinet[lustred] = cabinet.get(lustred, 0) + 1
			notice = "Lustred one %s" % Data.name_of(tile_key)
			state_changed.emit()
			return


func fire_one() -> void:
	var clays := Data.CLAYS.keys()
	var glazes := Data.GLAZES.keys()
	var tile_key := Data.key(clays.pick_random(), glazes.pick_random(),
			["oxidation", "reduction"].pick_random())
	cabinet[tile_key] = cabinet.get(tile_key, 0) + 1
	notice = "Fired %s" % Data.name_of(tile_key)
	state_changed.emit()


# --- frame -----------------------------------------------------------------------------------


func _show_variant(index: int) -> void:
	variant_index = wrapi(index, 0, VARIANTS.size())
	if variant:
		variant.queue_free()
	variant = VARIANTS[variant_index].new()
	variant.main = self
	variant.position = Vector2(0, 0)
	variant.size = Vector2(1180, 820)
	add_child(variant)
	move_child(variant, 0)
	switcher_label.text = "PROTOTYPE  ·  " + VARIANT_NAMES[variant_index]
	notice = ""
	state_changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_BRACKETLEFT:
		_show_variant(variant_index - 1)
	elif key.keycode == KEY_BRACKETRIGHT:
		_show_variant(variant_index + 1)


func _build_side_column() -> void:
	var side := Data.panel(Color(0.08, 0.08, 0.11), 0)
	side.position = Vector2(1190, 0)
	side.size = Vector2(410, 900)
	add_child(side)
	var box := VBoxContainer.new()
	side.add_child(box)
	Data.label(box, "STATE (prototype only)", 13, Data.MUTED)
	var row := HBoxContainer.new()
	box.add_child(row)
	Data.button(row, "Lustre one copy", lustre_one)
	Data.button(row, "Fire a tile", fire_one)
	Data.button(row, "New bag", new_bag)
	notice_label = Data.label(box, "", 14, Data.GOLD)
	state_label = Data.label(box, "", 12)


func _refresh_side() -> void:
	notice_label.text = notice
	var lines: Array[String] = []
	lines.append("Rules: %d-%d tiles · copy cap %d (ignores lustre) · shortlist %d" % [
		Data.MIN_SIZE, Data.MAX_SIZE, Data.COPY_CAP, Data.SHORTLIST])
	lines.append("Travelling: %d/%d" % [travelling_count(), Data.SHORTLIST])
	lines.append("")
	for index in bags.size():
		var bag: Dictionary = bags[index]
		var info := status(bag)
		lines.append("%s%s  [%s]  owned %d / listed %d%s" % [
			"▶ " if index == selected_bag else "", bag["name"], info["state"], info["owned"],
			info["listed"], "  ✈" if bag["travelling"] else ""])
		for tile_key: String in info["missing"]:
			lines.append("    missing %d × %s" % [info["missing"][tile_key], Data.name_of(tile_key)])
	lines.append("")
	lines.append("CABINET")
	var keys := cabinet.keys()
	keys.sort()
	for tile_key: String in keys:
		if cabinet[tile_key] > 0:
			lines.append("  %d × %s" % [cabinet[tile_key], Data.name_of(tile_key)])
	state_label.text = "\n".join(lines)


func _build_switcher() -> void:
	var pill := Data.panel(Color(0.95, 0.95, 0.95), 22, 8)
	pill.position = Vector2(300, 840)
	pill.custom_minimum_size = Vector2(580, 0)
	add_child(pill)
	var bar := HBoxContainer.new()
	pill.add_child(bar)
	Data.button(bar, "  [  ", func() -> void: _show_variant(variant_index - 1))
	switcher_label = Label.new()
	switcher_label.add_theme_color_override("font_color", Color.BLACK)
	switcher_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	switcher_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(switcher_label)
	Data.button(bar, "  ]  ", func() -> void: _show_variant(variant_index + 1))


## Writes a render of every variant to `directory`, then quits. Used to check the prototype.
func _capture(directory: String) -> void:
	for index in VARIANTS.size():
		_show_variant(index)
		await _frames(6)
		_save(directory, "%d_open" % index)
		if variant.has_method("capture_step"):
			variant.capture_step()
			await _frames(6)
			_save(directory, "%d_step" % index)
	lustre_one()
	_show_variant(0)
	await _frames(6)
	_save(directory, "after_lustre")
	get_tree().quit()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _save(directory: String, file_name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [directory, file_name])
