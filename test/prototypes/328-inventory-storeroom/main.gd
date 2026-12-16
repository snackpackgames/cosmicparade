extends Control
## PROTOTYPE (#328) -- throwaway. What do the Inventory menu and its Storeroom tab look like, and
## how does lifting from it hand over to the carry verb? Three radically different shells over one
## in-memory storeroom and a flat mock of the realm board, cycled with the bottom bar or [ and ]:
##
##   A -- full-screen menu: a modal with tabs, cards and a detail pane. Lifting closes it.
##   B -- tray: a hotbar along the bottom with a slot per piece. It stays open while carrying.
##   C -- drawer: a list down the right with an expanding detail row. During a carry it folds to
##        a rail naming what is held and how to end the carry.
##
## Settled before this was built (map #324):
##   - The Storeroom counts unplaced furniture and shrines per definition, with no capacity. Shrines
##     are a held count; shrine capacity only limits how many stand at once (#325).
##   - A lift from the storeroom takes the piece out of the count; cancel puts it back. Stow is a
##     third way out of a carry. Displaced pieces return automatically and visibly, and a shrine's
##     offering is pulled out on entry (#326).
##   - Inventory is the unified menu, one tab per store; only the Storeroom tab is built (#327).
##
## Board controls: click a piece to lift it, click to place, right-click or Esc to cancel, R to
## rotate, X to stow (placeholder binding), I to open or close the Inventory.
## The right column shows the whole state, and its buttons make the edges happen.

signal state_changed
signal arrived(key: String)

const Data := preload("res://data.gd")
const VARIANTS := [
	preload("res://variant_a.gd"),
	preload("res://variant_b.gd"),
	preload("res://variant_c.gd"),
	preload("res://variant_d.gd"),
]
const VARIANT_NAMES := ["A: Full-screen menu", "B: Tray", "C: Drawer", "D: Menu that pins"]
const BOARD_AREA := Rect2(0, 0, 1180, 900)
const BOARD_CENTRE := Vector2(560, 400)
const HEX_SIZE := 38.0
const FLIGHT_SECONDS := 0.7

var storeroom := {}
var shrine_capacity := Data.STARTING_SHRINE_CAPACITY
var placements: Array = []
var fruit := 2
var carry := {}
var sticky_orientation := 0
var targeted_hex := Vector2i.ZERO
var notice := ""
var flights: Array = []
var variant_index := 0
var variant: Control
var board: Control
var flight_layer: Control
var state_label: Label
var notice_label: Label
var switcher_label: Label


func _ready() -> void:
	_seed()
	board = Control.new()
	board.position = BOARD_AREA.position
	board.size = BOARD_AREA.size
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(_draw_board)
	add_child(board)
	_build_side_column()
	flight_layer = Control.new()
	flight_layer.size = Vector2(1600, 900)
	flight_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight_layer.draw.connect(_draw_flights)
	flight_layer.z_index = 10
	add_child(flight_layer)
	_build_switcher()
	state_changed.connect(_refresh)
	_show_variant(3)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_capture(args[0])


func _seed() -> void:
	storeroom = Data.PLACEHOLDER_SET.duplicate()
	shrine_capacity = Data.STARTING_SHRINE_CAPACITY
	fruit = 2
	sticky_orientation = 0
	notice = ""
	placements = [
		{"key": "stool", "hexes": [Vector2i(-2, 1)], "orientation": 0, "offering": ""},
		{"key": "bench", "hexes": Data.footprint_at("bench", Vector2i(1, 2), 0), "orientation": 0,
			"offering": ""},
		{"key": "stone", "hexes": [Vector2i(4, -2)], "orientation": 0, "offering": ""},
		{"key": "shrine", "hexes": [Vector2i(0, -3)], "orientation": 0, "offering": "Moss Plum"},
	]


# --- rules -------------------------------------------------------------------------------------


func placed_shrines() -> int:
	return placements.filter(func(p: Dictionary) -> bool: return p.key == "shrine").size()


## Why a storeroom piece can't be lifted right now, or "" if it can.
func lift_refusal(key: String) -> String:
	if not carry.is_empty():
		return "Already carrying"
	if storeroom.get(key, 0) <= 0:
		return "None left"
	if key == "shrine" and placed_shrines() >= shrine_capacity:
		return "Shrine capacity full (%d/%d)" % [placed_shrines(), shrine_capacity]
	return ""


func lift_from_inventory(key: String) -> void:
	var refusal := lift_refusal(key)
	if refusal != "":
		notice = refusal
		state_changed.emit()
		return
	storeroom[key] -= 1
	carry = {"key": key, "orientation": sticky_orientation, "origin": {}}
	notice = "Lifted %s from the Storeroom" % Data.PIECES[key].name
	if variant.has_method("on_carry_started"):
		variant.on_carry_started()
	state_changed.emit()


func occupant(hex: Vector2i) -> Dictionary:
	for placement in placements:
		if placement.hexes.has(hex):
			return placement
	return {}


func carry_hexes() -> Array[Vector2i]:
	return Data.footprint_at(carry.key, targeted_hex, carry.orientation)


func carry_refusal() -> String:
	for hex in carry_hexes():
		if not Data.on_board(hex):
			return "Off the board"
		if not occupant(hex).is_empty():
			return "Occupied"
	if carry.key == "stone" and Data.distance(targeted_hex) != Data.BOARD_RADIUS:
		return "Board position: on the edge"
	if carry.key == "shrine" and placed_shrines() >= shrine_capacity:
		return "Shrine capacity"
	return ""


func place() -> void:
	if carry.is_empty() or carry_refusal() != "":
		return
	var offering: String = carry.origin.get("offering", "")
	placements.append(
		{"key": carry.key, "hexes": carry_hexes(), "orientation": carry.orientation,
			"offering": offering}
	)
	if carry.origin.is_empty():
		sticky_orientation = carry.orientation
	notice = "Placed %s" % Data.PIECES[carry.key].name
	carry = {}
	state_changed.emit()


func cancel() -> void:
	if carry.is_empty():
		return
	if carry.origin.is_empty():
		_return_to_storeroom(carry.key, "", _ghost_point())
		notice = "Cancelled: back to the Storeroom"
	else:
		placements.append(carry.origin)
		notice = "Cancelled: back where it stood"
	carry = {}
	state_changed.emit()


func stow() -> void:
	if carry.is_empty():
		return
	_return_to_storeroom(carry.key, carry.origin.get("offering", ""), _ghost_point())
	notice = "Stowed %s" % Data.PIECES[carry.key].name
	carry = {}
	state_changed.emit()


func rotate_carry() -> void:
	if carry.is_empty():
		return
	carry.orientation = posmod(carry.orientation + 1, 6)
	state_changed.emit()


func lift_from_board(hex: Vector2i) -> void:
	var placement := occupant(hex)
	if placement.is_empty():
		return
	placements.erase(placement)
	carry = {"key": placement.key, "orientation": placement.orientation, "origin": placement}
	targeted_hex = hex
	notice = "Lifted %s from the board" % Data.PIECES[placement.key].name
	state_changed.emit()


# The count goes up at once; the flight is how the player sees it. A shrine's offering is pulled out
# on the way in (#326).
func _return_to_storeroom(key: String, offering: String, from: Vector2) -> void:
	storeroom[key] = storeroom.get(key, 0) + 1
	if offering != "":
		fruit += 1
		notice += " (offering pulled out)"
	flights.append({"key": key, "from": from, "t": 0.0})


# --- debug actions -----------------------------------------------------------------------------


func debug_refill() -> void:
	storeroom = Data.PLACEHOLDER_SET.duplicate()
	notice = "Refilled to the placeholder set"
	state_changed.emit()


func debug_swell() -> void:
	shrine_capacity += 1
	storeroom.shrine += 1
	notice = "Swell: +1 shrine capacity and +1 shrine"
	state_changed.emit()


func debug_spare_shrine() -> void:
	storeroom.shrine += 1
	notice = "A spare shrine with no capacity for it"
	state_changed.emit()


## A wing carry that shakes loose every piece in the outer two rings, at most three of them.
func debug_displace() -> void:
	var loose := placements.filter(
		func(p: Dictionary) -> bool: return Data.distance(p.hexes[0]) >= 3
	)
	loose = loose.slice(0, 3)
	notice = "Wing placed: %d displaced" % loose.size()
	for placement in loose:
		placements.erase(placement)
		var point := BOARD_CENTRE + Data.hex_to_pixel(placement.hexes[0], HEX_SIZE)
		_return_to_storeroom(placement.key, placement.offering, point)
	state_changed.emit()


func debug_offer() -> void:
	for placement in placements:
		if placement.key == "shrine" and placement.offering == "" and fruit > 0:
			placement.offering = "Moss Plum"
			fruit -= 1
	notice = "Offered fruit to every empty shrine"
	state_changed.emit()


# --- input -------------------------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_BRACKETLEFT:
				_show_variant(variant_index - 1)
			KEY_BRACKETRIGHT:
				_show_variant(variant_index + 1)
			KEY_I:
				variant.toggle()
			KEY_R:
				rotate_carry()
			KEY_X:
				stow()
			KEY_ESCAPE:
				if not carry.is_empty():
					cancel()
				elif variant.is_open():
					variant.toggle()
		return
	if variant.blocks_board():
		return
	if event is InputEventMouseMotion and BOARD_AREA.has_point(event.position):
		var hex := Data.pixel_to_hex(event.position - BOARD_CENTRE, HEX_SIZE)
		if hex != targeted_hex:
			targeted_hex = hex
			board.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if carry.is_empty():
				lift_from_board(targeted_hex)
			else:
				place()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()


func _process(delta: float) -> void:
	if flights.is_empty():
		return
	for flight in flights:
		flight.t += delta / FLIGHT_SECONDS
	var landed := flights.filter(func(f: Dictionary) -> bool: return f.t >= 1.0)
	for flight in landed:
		flights.erase(flight)
		arrived.emit(flight.key)
	flight_layer.queue_redraw()


# --- drawing -----------------------------------------------------------------------------------


func _ghost_point() -> Vector2:
	return BOARD_CENTRE + Data.hex_to_pixel(targeted_hex, HEX_SIZE)


func _draw_board() -> void:
	board.draw_rect(Rect2(Vector2.ZERO, BOARD_AREA.size), Color(0.07, 0.05, 0.14))
	for hex in Data.board_hexes():
		var point := BOARD_CENTRE + Data.hex_to_pixel(hex, HEX_SIZE)
		var shade := 0.2 if Data.distance(hex) < Data.BOARD_RADIUS else 0.26
		board.draw_colored_polygon(Data.hex_polygon(point, HEX_SIZE * 0.96), Color(shade, shade,
			shade + 0.08))
	for placement in placements:
		for hex in placement.hexes:
			var point := BOARD_CENTRE + Data.hex_to_pixel(hex, HEX_SIZE)
			board.draw_colored_polygon(Data.hex_polygon(point, HEX_SIZE * 0.85),
				Data.PIECES[placement.key].colour)
		if placement.offering != "":
			var centre := BOARD_CENTRE + Data.hex_to_pixel(placement.hexes[0], HEX_SIZE)
			board.draw_circle(centre, 8, Color(0.7, 0.2, 0.6))
	if not carry.is_empty():
		var refused := carry_refusal() != ""
		var colour: Color = Data.PIECES[carry.key].colour
		colour.a = 0.55
		for hex in carry_hexes():
			var point := BOARD_CENTRE + Data.hex_to_pixel(hex, HEX_SIZE)
			board.draw_colored_polygon(Data.hex_polygon(point, HEX_SIZE * 0.85),
				Color(0.9, 0.2, 0.2, 0.55) if refused else colour)
		var text := carry_refusal()
		if text != "":
			board.draw_string(ThemeDB.fallback_font, _ghost_point() + Vector2(30, -30), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.6, 0.6))
	else:
		var point := BOARD_CENTRE + Data.hex_to_pixel(targeted_hex, HEX_SIZE)
		if Data.on_board(targeted_hex):
			var outline := Data.hex_polygon(point, HEX_SIZE * 0.9)
			outline.append(outline[0])
			board.draw_polyline(outline, Color(1, 1, 1, 0.6), 2.0)
	board.draw_string(ThemeDB.fallback_font, Vector2(16, 28),
		"Click lift/place · RMB/Esc cancel · R rotate · X stow · I inventory",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.7, 0.8))


func _draw_flights() -> void:
	for flight in flights:
		var target: Vector2 = variant.return_target(flight.key)
		var t: float = ease(flight.t, -2.0)
		var lifted := Vector2(0, -120) * sin(PI * t)
		var point: Vector2 = flight.from.lerp(target, t) + lifted
		Data.draw_footprint(flight_layer, flight.key, point, 14.0 * (1.0 - 0.5 * t))


# --- chrome ------------------------------------------------------------------------------------


func _refresh() -> void:
	board.queue_redraw()
	notice_label.text = notice
	var lines: Array[String] = ["STOREROOM"]
	for key in Data.ORDER:
		lines.append("  %-15s %d" % [Data.PIECES[key].name, storeroom.get(key, 0)])
	lines.append("")
	lines.append("Shrine capacity  %d placed / %d" % [placed_shrines(), shrine_capacity])
	lines.append("Fruit (Moss Plum) %d" % fruit)
	lines.append("Sticky orientation %d" % sticky_orientation)
	lines.append("")
	lines.append("BOARD (%d pieces)" % placements.size())
	for placement in placements:
		var extra: String = " + " + placement.offering if placement.offering != "" else ""
		lines.append("  %s at %s%s" % [Data.PIECES[placement.key].name, placement.hexes[0], extra])
	lines.append("")
	if carry.is_empty():
		lines.append("CARRY  none")
	else:
		var source := "storeroom" if carry.origin.is_empty() else "board"
		lines.append("CARRY  %s from %s, turn %d" % [Data.PIECES[carry.key].name, source,
			carry.orientation])
		var refusal := carry_refusal()
		lines.append("  target %s: %s" % [targeted_hex, "refused, " + refusal if refusal != ""
			else "ok"])
	state_label.text = "\n".join(lines)


func _build_side_column() -> void:
	var column := VBoxContainer.new()
	column.position = Vector2(1190, 12)
	column.custom_minimum_size = Vector2(400, 0)
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	column.add_child(Data.label("STATE (not part of any variant)", 14, Color(0.6, 0.6, 0.6)))
	state_label = Data.label("", 14)
	state_label.add_theme_font_override("font", SystemFont.new())
	column.add_child(state_label)
	notice_label = Data.label("", 15, Color(1, 0.85, 0.4))
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	notice_label.custom_minimum_size = Vector2(390, 40)
	column.add_child(notice_label)
	for action in [
		["Refill storeroom", debug_refill],
		["Swell (+1 capacity, +1 shrine)", debug_swell],
		["Spare shrine (capacity full edge)", debug_spare_shrine],
		["Offer fruit to empty shrines", debug_offer],
		["Wing carry displaces outer pieces", debug_displace],
	]:
		var button := Button.new()
		button.text = action[0]
		button.pressed.connect(action[1])
		button.focus_mode = Control.FOCUS_NONE
		column.add_child(button)


func _build_switcher() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(BOARD_AREA.size.x / 2.0 - 170, 856)
	bar.custom_minimum_size = Vector2(340, 36)
	bar.z_index = 20
	var style := Data.panel(Color(1, 0.2, 0.6, 0.9), 18)
	style.set_content_margin_all(4)
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", style)
	holder.position = bar.position
	holder.z_index = 20
	add_child(holder)
	holder.add_child(bar)
	bar.position = Vector2.ZERO
	var previous := Button.new()
	previous.text = "<"
	previous.focus_mode = Control.FOCUS_NONE
	previous.pressed.connect(func() -> void: _show_variant(variant_index - 1))
	bar.add_child(previous)
	switcher_label = Data.label("", 16)
	switcher_label.custom_minimum_size = Vector2(260, 0)
	switcher_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(switcher_label)
	var next := Button.new()
	next.text = ">"
	next.focus_mode = Control.FOCUS_NONE
	next.pressed.connect(func() -> void: _show_variant(variant_index + 1))
	bar.add_child(next)


func _show_variant(index: int) -> void:
	variant_index = posmod(index, VARIANTS.size())
	if variant != null:
		variant.queue_free()
	variant = VARIANTS[variant_index].new()
	variant.main = self
	variant.position = BOARD_AREA.position
	variant.size = BOARD_AREA.size
	variant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(variant)
	move_child(variant, board.get_index() + 1)
	switcher_label.text = VARIANT_NAMES[variant_index] + "   [ ]"
	state_changed.emit()


# --- capture -----------------------------------------------------------------------------------


# Renders each variant closed, open, mid-carry and mid-return, then quits. Output goes to `dir`,
# which should be outside the repo.
func _capture(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for index in VARIANTS.size():
		_seed()
		carry = {}
		flights.clear()
		_show_variant(index)
		var letter: String = ["a", "b", "c", "d"][index]
		if variant.is_open():
			variant.toggle()
		await _shot(dir, letter + "1_closed")
		variant.toggle()
		await _shot(dir, letter + "2_open")
		targeted_hex = Vector2i(-1, -1)
		lift_from_inventory("bench")
		await _shot(dir, letter + "3_carrying")
		stow()
		debug_displace()
		for i in 12:
			await get_tree().process_frame
		await _shot(dir, letter + "4_returning")
		for i in 60:
			await get_tree().process_frame
		for hex in [Vector2i(-3, 0), Vector2i(2, -1)]:
			targeted_hex = hex
			lift_from_inventory("shrine")
			place()
		if not variant.is_open():
			variant.toggle()
		await _shot(dir, letter + "5_capacity_full")
	variant.pin("tray")
	await _shot(dir, "d6_pinned_tray")
	variant.toggle()
	await _shot(dir, "d7_full_from_tray")
	variant.pin("drawer")
	targeted_hex = Vector2i(-2, -1)
	lift_from_inventory("stool")
	await _shot(dir, "d8_drawer_carrying")
	cancel()
	variant.minimize()
	await _shot(dir, "d9_minimized")
	get_tree().quit()


func _shot(dir: String, name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
