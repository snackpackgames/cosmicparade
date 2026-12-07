extends Control
## PROTOTYPE (#256) -- A: hex hops + action ring. Every spirit stands on one hex and hops to a
## neighbour every second or two, with a little arc; it favours hexes of the domain it likes and
## a visitor keeps within 3 hexes of the shrine that drew it. Clicking a spirit opens a ring of
## its verbs around it: Gift (a second ring of gifts) and Bond (a popover). A disc on the ground
## under each spirit says visiting (green) or summoned (gold). An unmet spirit's outline stands
## still at its shrine as a ghost.

const Data := preload("res://data.gd")

var main: Node3D
var hops := {}
var selected: Dictionary = {}
var ring: Control
var showing := ""


func setup(main_node: Node3D) -> void:
	main = main_node
	for spirit: Dictionary in main.spirits:
		hops[spirit["name"]] = {"hex": spirit["home"], "timer": randf_range(0.2, 1.5)}
		_decorate(spirit)
	main.state_changed.connect(_redraw_ring)
	main.set_status("Click a spirit.")


func _decorate(spirit: Dictionary) -> void:
	var node: Node3D = spirit["node"]
	if spirit["state"] != "outline":
		var disc := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.34
		mesh.bottom_radius = 0.34
		mesh.height = 0.02
		mesh.material = Data.material(Data.state_colour(spirit), 0.85)
		disc.mesh = mesh
		disc.position = Vector3(0, 0.01, 0)
		node.add_child(disc)
	var tag := Label3D.new()
	tag.text = spirit["name"] if spirit["state"] != "outline" else "?"
	tag.font_size = 36
	tag.pixel_size = 0.004
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 0.95, 0)
	node.add_child(tag)


func _process(delta: float) -> void:
	for spirit: Dictionary in main.spirits:
		if spirit["state"] in ["outline", "away"]:
			continue
		var hop: Dictionary = hops[spirit["name"]]
		hop["timer"] -= delta
		if hop["timer"] <= 0.0:
			hop["timer"] = randf_range(1.0, 2.2)
			_hop(spirit, hop)
	if ring:
		ring.position = main.screen_of(selected)


func _hop(spirit: Dictionary, hop: Dictionary) -> void:
	var options := []
	var weights := []
	for next: Vector2i in Data.neighbours(hop["hex"]):
		if Data.distance(Vector2i.ZERO, next) > Data.RADIUS:
			continue
		if spirit["state"] == "visiting" and Data.distance(next, spirit["home"]) > 3:
			continue
		options.append(next)
		weights.append(4.0 if Data.domain_of(next) == spirit["likes"] else 1.0)
	if options.is_empty():
		return
	var pick: float = randf() * weights.reduce(func(a: float, b: float) -> float: return a + b)
	var chosen: Vector2i = options[-1]
	for index in options.size():
		pick -= weights[index]
		if pick <= 0.0:
			chosen = options[index]
			break
	var node: Node3D = spirit["node"]
	var from := node.position
	var to := Data.centre(chosen)
	hop["hex"] = chosen
	node.look_at(Vector3(to.x, node.position.y, to.z) + Vector3(0.001, 0, 0), Vector3.UP)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		node.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 0.35, 0), 0.0, 1.0, 0.45)


func _unhandled_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if not (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT):
		return
	var spirit: Dictionary = main.spirit_at(mouse.position)
	if spirit.is_empty():
		_close()
		return
	selected = spirit
	showing = "verbs"
	_redraw_ring()
	get_viewport().set_input_as_handled()


func _close() -> void:
	selected = {}
	showing = ""
	_redraw_ring()


func _redraw_ring() -> void:
	if ring:
		ring.queue_free()
		ring = null
	if selected.is_empty():
		return
	ring = Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring)
	ring.position = main.screen_of(selected)
	if selected["state"] == "outline":
		_bubble(Vector2(-150, -120), "Something is drawn to this shrine's fruit,\n"
				+ "but the ground here isn't quite right for it yet.")
		return
	var verbs := [
		["Gift ▸", Vector2(-120, -40), func() -> void: _switch("gifts")],
		["Bond", Vector2(40, -40), func() -> void: _switch("bond")],
		["✕", Vector2(-25, 40), _close],
	]
	for verb: Array in verbs:
		var node := Data.button(ring, verb[0], verb[2])
		node.custom_minimum_size = Vector2(80, 36)
		node.position = verb[1]
	if showing == "gifts":
		_gift_ring()
	elif showing == "bond":
		_bond_popover()


func _switch(what: String) -> void:
	showing = what
	_redraw_ring()


func _gift_ring() -> void:
	if selected["gifted"]:
		_bubble(Vector2(-200, -150), "%s has had its gift this parade." % selected["name"])
		return
	var angle := -2.4
	for gift: String in main.gift_stock:
		var mark: String = Data.TASTE_MARKS[selected["tastes"][gift]] \
				if selected["known"].has(gift) else "?"
		var give := func() -> void:
			showing = "bond"
			main.give_gift(selected, gift)
		var node := Data.button(ring, "%s %s ×%d" % [mark, gift, main.gift_stock[gift]], give,
				main.gift_stock[gift] <= 0)
		node.position = Vector2(cos(angle), sin(angle)) * 150 - Vector2(70, 16)
		angle += 0.7


func _bond_popover() -> void:
	var card := Data.panel(Color(0.1, 0.1, 0.16, 0.95), 10)
	card.position = Vector2(140, -60)
	ring.add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	var tier := Data.tier_of(selected["points"])
	Data.label(box, "%s · %s" % [selected["name"], Data.state_text(selected)], 15,
			Data.state_colour(selected))
	Data.label(box, "Bond tier %s" % Data.ROMAN[tier], 18)
	Data.bond_bar(box, selected["points"])
	Data.label(box, "Lustres this parade: %d of %d" % [main.lustres_left(selected), tier], 13,
			Data.GOLD)
	for gift: String in selected["tastes"]:
		var known: bool = selected["known"].has(gift)
		Data.label(box, "%s %s" % [Data.TASTE_MARKS[selected["tastes"][gift]] if known else "?",
				gift if known else "???"], 13, Color.WHITE if known else Data.MUTED)


func _bubble(offset: Vector2, text: String) -> void:
	var card := Data.panel(Color(0.12, 0.12, 0.2, 0.95), 10)
	card.position = offset
	ring.add_child(card)
	Data.label(card, text, 14, Data.OUTLINE_COLOUR)


func capture_step() -> void:
	selected = main.spirits[0]
	showing = "bond"
	_redraw_ring()
