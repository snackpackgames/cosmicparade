extends Control
## PROTOTYPE (#256) -- C: tethered + bubble + drag gifts. A visitor belongs to the shrine that drew
## it: it drifts hex to hex within 2 of that shrine, returns to the shrine every third move, and a
## thread runs from it to the shrine, so "who drew whom" is always visible. A summoned spirit
## attends the Altar the same way, with a gold halo instead of a thread. Clicking a spirit opens a
## speech bubble over it (mood, bond pips, lustres left). Gifts are dragged from the hotbar at the
## bottom left and dropped on a spirit. An unmet spirit's outline flickers at its shrine.

const Data := preload("res://data.gd")

var main: Node3D
var drifts := {}
var threads := {}
var selected: Dictionary = {}
var bubble: PanelContainer
var hotbar: HBoxContainer
var dragging := ""
var drag_chip: Label
var clock := 0.0


func setup(main_node: Node3D) -> void:
	main = main_node
	for spirit: Dictionary in main.spirits:
		drifts[spirit["name"]] = {"hex": spirit["home"], "timer": randf_range(0.3, 1.5),
				"moves": 0}
		_decorate(spirit)
	main.state_changed.connect(_redraw)
	_redraw()
	main.set_status("Click a spirit, or drag a gift from the hotbar onto one.")


func _decorate(spirit: Dictionary) -> void:
	var node: Node3D = spirit["node"]
	if spirit["state"] == "visiting":
		var thread := MeshInstance3D.new()
		thread.mesh = ImmediateMesh.new()
		thread.material_override = Data.material(Data.VISIT_COLOUR)
		main.add_child(thread)
		threads[spirit["name"]] = thread
		node.tree_exiting.connect(thread.queue_free)
	elif spirit["state"] == "summoned":
		var halo := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.16
		torus.outer_radius = 0.22
		torus.material = Data.material(Data.SUMMON_COLOUR)
		halo.mesh = torus
		halo.position = Vector3(0, 0.88, 0)
		node.add_child(halo)


func _process(delta: float) -> void:
	clock += delta
	for spirit: Dictionary in main.spirits:
		var node: Node3D = spirit["node"]
		if spirit["state"] == "outline":
			var body: MeshInstance3D = node.get_node("Body")
			body.transparency = 0.55 + 0.35 * sin(clock * 5.0)
			continue
		if spirit["state"] == "away":
			continue
		var drift: Dictionary = drifts[spirit["name"]]
		drift["timer"] -= delta
		if drift["timer"] <= 0.0:
			drift["timer"] = randf_range(1.2, 2.4)
			_drift(spirit, drift)
		var target := Data.centre(drift["hex"]) + Vector3(0.3, 0, 0.3)
		node.position = node.position.lerp(target, minf(1.0, delta * 2.5))
		if threads.has(spirit["name"]):
			_draw_thread(threads[spirit["name"]], node.position + Vector3(0, 0.4, 0),
					Data.centre(spirit["home"]) + Vector3(0, 0.7, 0))
	if bubble and not selected.is_empty():
		bubble.position = main.screen_of(selected, 1.1) - Vector2(bubble.size.x / 2, bubble.size.y)
	if drag_chip:
		drag_chip.position = get_viewport().get_mouse_position() + Vector2(12, 12)


func _drift(spirit: Dictionary, drift: Dictionary) -> void:
	drift["moves"] += 1
	if drift["moves"] % 3 == 0:
		drift["hex"] = spirit["home"]
		return
	var options := []
	for next: Vector2i in Data.neighbours(drift["hex"]):
		var reach := 1 if spirit["state"] == "summoned" else 2
		if Data.distance(next, spirit["home"]) <= reach and Data.distance(Vector2i.ZERO, next) <= 3:
			options.append(next)
	if not options.is_empty():
		drift["hex"] = options.pick_random()


func _draw_thread(thread: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var mesh: ImmediateMesh = thread.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 11:
		var t := i / 10.0
		mesh.surface_add_vertex(from.lerp(to, t) + Vector3(0, -sin(t * PI) * 0.25, 0))
	mesh.surface_end()


func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse and not mouse.pressed and dragging != "":
		var spirit: Dictionary = main.spirit_at(mouse.position)
		if spirit.is_empty():
			main.set_status("Dropped the %s on nothing." % dragging)
		else:
			main.give_gift(spirit, dragging)
			selected = spirit
		dragging = ""
		drag_chip.queue_free()
		drag_chip = null
		_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		selected = main.spirit_at(mouse.position)
		_redraw()


func _start_drag(gift: String) -> void:
	if main.gift_stock[gift] <= 0:
		return
	dragging = gift
	drag_chip = Data.label(self, "❀ " + gift, 16, Data.GOLD)


func _redraw() -> void:
	if hotbar:
		hotbar.queue_free()
	hotbar = HBoxContainer.new()
	hotbar.position = Vector2(20, 780)
	add_child(hotbar)
	Data.label(hotbar, "Drag a gift:  ", 14, Data.MUTED)
	for gift: String in main.gift_stock:
		var chip := Data.button(hotbar, "❀ %s ×%d" % [gift, main.gift_stock[gift]], Callable(),
				main.gift_stock[gift] <= 0)
		chip.button_down.connect(_start_drag.bind(gift))
	if bubble:
		bubble.queue_free()
		bubble = null
	if selected.is_empty():
		return
	bubble = Data.panel(Color(0.97, 0.95, 0.9), 16, 12)
	add_child(bubble)
	var box := VBoxContainer.new()
	bubble.add_child(box)
	if selected["state"] == "outline":
		Data.label(box, "…a shape, waiting at the shrine.\nIt wants something the ground here "
				+ "doesn't have yet.", 14, Color(0.2, 0.2, 0.3))
		return
	var tier := Data.tier_of(selected["points"])
	Data.label(box, "%s  ·  %s" % [selected["name"], Data.state_text(selected)], 15,
			Color(0.15, 0.15, 0.2))
	var pips := ""
	for i in 3:
		pips += "◆ " if i < tier else "◇ "
	var row := HBoxContainer.new()
	box.add_child(row)
	Data.label(row, pips, 18, Color(0.7, 0.45, 0.1))
	Data.bond_bar(row, selected["points"], 110).size_flags_vertical = SIZE_SHRINK_CENTER
	var mood := "It hums, waiting for a gift." if not selected["gifted"] \
			else "It is content for this parade."
	var loves := []
	for gift: String in selected["known"]:
		if selected["tastes"][gift] != "neutral":
			loves.append("%s %s" % [Data.TASTE_MARKS[selected["tastes"][gift]], gift])
	if not loves.is_empty():
		mood += "\nKnown: " + ", ".join(loves)
	Data.label(box, mood, 13, Color(0.3, 0.3, 0.35))
	Data.label(box, "✦ %d lustres left this parade" % main.lustres_left(selected), 13,
			Color(0.6, 0.42, 0.05))


func capture_step() -> void:
	selected = main.spirits[0]
	_redraw()
