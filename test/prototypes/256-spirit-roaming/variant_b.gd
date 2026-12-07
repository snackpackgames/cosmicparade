extends Control
## PROTOTYPE (#256) -- B: free glide + docked card. Spirits glide continuously over the ground,
## not hex to hex: each picks a point on a hex of the domain it likes, walks there riding the
## ground's height, pauses, and picks again. Clicking a spirit docks a card on the left with
## everything at once: state, bond tier and progress, lustres left, every taste (or ???), and a
## gift button per gift. An icon above each head says its state. An unmet spirit's outline waits
## beyond the board's edge, past the shrine whose fruit draws it.

const Data := preload("res://data.gd")
const SPEED := 0.9

var main: Node3D
var walks := {}
var selected: Dictionary = {}
var card: PanelContainer
var halo: MeshInstance3D


func setup(main_node: Node3D) -> void:
	main = main_node
	for spirit: Dictionary in main.spirits:
		walks[spirit["name"]] = {"target": spirit["node"].position, "pause": randf_range(0, 1)}
		_decorate(spirit)
	main.state_changed.connect(_redraw_card)
	main.set_status("Click a spirit.")


func _decorate(spirit: Dictionary) -> void:
	var node: Node3D = spirit["node"]
	var tag := Label3D.new()
	tag.font_size = 40
	tag.pixel_size = 0.004
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 8
	tag.position = Vector3(0, 1.0, 0)
	match spirit["state"]:
		"visiting":
			tag.text = "◌ %s" % spirit["name"]
		"summoned":
			tag.text = "✦ %s · %d" % [spirit["name"], spirit["parades_left"]]
		_:
			tag.text = "?"
	tag.modulate = Data.state_colour(spirit)
	node.add_child(tag)
	if spirit["state"] == "outline":
		var shrine := Data.centre(spirit["home"])
		var outward := Vector3(shrine.x, 0, shrine.z).normalized()
		node.position = Vector3(shrine.x, 0.0, shrine.z) + outward * 2.6


func _process(delta: float) -> void:
	for spirit: Dictionary in main.spirits:
		if spirit["state"] in ["outline", "away"]:
			continue
		var walk: Dictionary = walks[spirit["name"]]
		var node: Node3D = spirit["node"]
		if walk["pause"] > 0.0:
			walk["pause"] -= delta
			continue
		var target: Vector3 = walk["target"]
		var flat := Vector3(target.x - node.position.x, 0, target.z - node.position.z)
		if flat.length() < 0.05:
			walk["pause"] = randf_range(0.8, 2.5)
			walk["target"] = _pick_target(spirit)
			continue
		var step := flat.normalized() * minf(SPEED * delta, flat.length())
		node.look_at(node.position + flat + Vector3(0.001, 0, 0), Vector3.UP)
		node.position += step
		var ground := Data.top_y(Data.hex_at(node.position))
		node.position.y = lerpf(node.position.y, ground, minf(1.0, delta * 8.0))
	if halo and not selected.is_empty():
		halo.global_position = selected["node"].global_position + Vector3(0, 0.02, 0)


func _pick_target(spirit: Dictionary) -> Vector3:
	var liked := []
	for hex: Vector2i in Data.realm_hexes():
		if Data.domain_of(hex) == spirit["likes"] or spirit["state"] == "summoned":
			liked.append(hex)
	var hex: Vector2i = liked.pick_random()
	return Data.centre(hex) + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))


func _unhandled_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if not (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT):
		return
	if mouse.position.x < 380 and card:
		return
	selected = main.spirit_at(mouse.position)
	_redraw_card()


func _redraw_card() -> void:
	if card:
		card.queue_free()
		card = null
	if halo:
		halo.queue_free()
		halo = null
	if selected.is_empty():
		return
	halo = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.38
	ring_mesh.outer_radius = 0.46
	ring_mesh.material = Data.material(Color.WHITE, 0.8)
	halo.mesh = ring_mesh
	main.add_child(halo)
	card = Data.panel(Color(0.09, 0.09, 0.14, 0.95), 12, 16)
	card.position = Vector2(16, 60)
	card.custom_minimum_size = Vector2(350, 0)
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	if selected["state"] == "outline":
		Data.label(box, "An outline at the realm's edge", 18, Data.OUTLINE_COLOUR)
		Data.label(box, "Something waits past the east shrine. Its fruit is right;\nthe ground "
				+ "around the shrine isn't, yet.", 14, Data.MUTED)
		return
	Data.label(box, selected["name"], 22)
	Data.label(box, Data.state_text(selected), 14, Data.state_colour(selected))
	var tier := Data.tier_of(selected["points"])
	var line := HBoxContainer.new()
	box.add_child(line)
	Data.label(line, "Bond  %s  " % Data.ROMAN[tier], 20)
	Data.bond_bar(line, selected["points"], 180).size_flags_vertical = SIZE_SHRINK_CENTER
	Data.label(box, "%d%% of the way to tier %s" % [Data.progress(selected["points"]) * 100,
			Data.ROMAN[mini(tier + 1, 3)]] if tier < 3 else "Highest tier reached", 13, Data.MUTED)
	Data.label(box, "✦ Lustres this parade: %d of %d (at the Altar)" % [
			main.lustres_left(selected), tier], 14, Data.GOLD)
	Data.label(box, "Gifts", 16)
	for gift: String in selected["tastes"]:
		var row := HBoxContainer.new()
		box.add_child(row)
		var known: bool = selected["known"].has(gift)
		var taste: String = selected["tastes"][gift]
		var name_label := Data.label(row, "%s  %s" % [Data.TASTE_MARKS[taste] if known else "?",
				gift], 15, Color.WHITE if known else Data.MUTED)
		name_label.custom_minimum_size = Vector2(170, 0)
		Data.label(row, taste.capitalize() if known else "???", 13, Data.MUTED) \
				.custom_minimum_size = Vector2(70, 0)
		Data.button(row, "Give (%d)" % main.gift_stock[gift],
				func() -> void: main.give_gift(selected, gift),
				selected["gifted"] or main.gift_stock[gift] <= 0)
	if selected["gifted"]:
		Data.label(box, "Gifted this parade ✓", 13, Data.VISIT_COLOUR)


func capture_step() -> void:
	selected = main.spirits[0]
	_redraw_card()
