extends Node3D
## PROTOTYPE (#256) -- throwaway. How does a spirit roam the realm, and what does interacting with
## one offer? Three radically different answers on one mock realm, cycled with the bottom bar or
## the arrow keys. Each pairs a way of moving with a way of interacting and a way of reading state:
##
##   A -- hex hops + action ring: spirits hop hex to hex with an arc, favouring their liked
##        domain; clicking one opens a ring (Gift, Bond); a disc on the ground shows visiting
##        (green) or summoned (gold); an unmet spirit's outline is a ghost at its shrine.
##   B -- free glide + docked card: spirits glide continuously over the ground and pause; clicking
##        one docks a card with everything (bond, tastes, gifts); an icon above each head shows
##        its state; the outline waits beyond the board's edge, past its shrine.
##   C -- tethered + bubble + drag: a visitor stays near the shrine that drew it on a visible
##        thread, a summoned spirit attends the Altar; clicking opens a speech bubble; gifts are
##        dragged from a hotbar onto a spirit; the outline flickers at its shrine.
##
## Settled before this was built (#250, #254, #255): visiting and summoned behave the same; gifts
## and lustring need a present spirit; one gift per spirit per parade; 3 bond tiers at 0 / 100 /
## 300; a spirit lustres up to its tier per parade; tastes are revealed when first given; an
## outline shows where a shrine holds a spirit's fruit but the influence falls short.
## The right column passes a parade, toggles the east shrine's influence and lustres at the Altar.

signal state_changed

const Data := preload("res://data.gd")
const VARIANTS := [
	preload("res://variant_a.gd"),
	preload("res://variant_b.gd"),
	preload("res://variant_c.gd"),
]
const VARIANT_NAMES := [
	"A: Hex hops + action ring",
	"B: Free glide + docked card",
	"C: Tethered + bubble + drag gifts",
]

var spirits: Array = Data.spirits()
var gift_stock := {"Moon Lily": 3, "Sun Daisy": 2, "Ember Bloom": 2}
var east_burgeon := false
var parade := 0
var camera: Camera3D
var ui: CanvasLayer
var variant_host: Control
var variant: Control
var variant_index := 0
var side_box: VBoxContainer
var status_label: Label
var switcher_label: Label


func _ready() -> void:
	_build_world()
	_build_ui()
	_show_variant(0)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_capture(args[0])


## Renders every variant with Moss Warden selected to <dir>/variant_<x>.png, then quits.
func _capture(directory: String) -> void:
	for index in VARIANTS.size():
		_show_variant(index)
		await get_tree().create_timer(2.5).timeout
		variant.capture_step()
		await get_tree().create_timer(0.6).timeout
		var image := get_viewport().get_texture().get_image()
		image.save_png("%s/variant_%s.png" % [directory, "abc"[index]])
	get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.keycode == KEY_LEFT:
			_show_variant(variant_index - 1)
		elif key.keycode == KEY_RIGHT:
			_show_variant(variant_index + 1)
		elif key.keycode == KEY_P:
			pass_parade()


func present(spirit: Dictionary) -> bool:
	return spirit["state"] in ["visiting", "summoned"]


func lustres_left(spirit: Dictionary) -> int:
	if not present(spirit):
		return 0
	return Data.tier_of(spirit["points"]) - spirit["lustred"]


## One gift per spirit per parade; the taste is revealed the first time that gift is given.
func give_gift(spirit: Dictionary, gift: String) -> String:
	if not present(spirit):
		return "%s isn't here to take a gift." % spirit["name"]
	if spirit["gifted"]:
		return "%s has had its gift this parade." % spirit["name"]
	if gift_stock.get(gift, 0) <= 0:
		return "No %s left." % gift
	var before := Data.tier_of(spirit["points"])
	var taste: String = spirit["tastes"][gift]
	gift_stock[gift] -= 1
	spirit["points"] += Data.GIFT_POINTS[taste]
	spirit["gifted"] = true
	var first: bool = not spirit["known"].has(gift)
	spirit["known"][gift] = true
	var text := "%s took the %s (+%d)." % [spirit["name"], gift, Data.GIFT_POINTS[taste]]
	if first:
		text += " It %s it." % {"neutral": "doesn't mind", "liked": "likes", "loved": "loves"}[taste]
	var after := Data.tier_of(spirit["points"])
	if after > before:
		text += "  Bond tier %s! A new lustre is unlocked." % Data.ROMAN[after]
	set_status(text)
	refresh()
	return text


func lustre_with(spirit: Dictionary) -> void:
	if lustres_left(spirit) <= 0:
		set_status("%s has lustred all it can this parade." % spirit["name"])
		return
	spirit["lustred"] += 1
	set_status("%s lustred a tile at the Altar. %d left this parade." % [spirit["name"],
			lustres_left(spirit)])
	refresh()


## Mock of pass_parade() (#251): summons count down, conditions are checked, gifts and lustre
## supply reset. Only the outline's condition is live, through the east shrine toggle.
func pass_parade() -> void:
	parade += 1
	var lines := PackedStringArray()
	for spirit: Dictionary in spirits:
		spirit["gifted"] = false
		spirit["lustred"] = 0
		if spirit["state"] == "summoned":
			spirit["parades_left"] -= 1
			if spirit["parades_left"] <= 0:
				spirit["state"] = "away"
				lines.append("%s's summon ended; its conditions don't hold, so it left." %
						spirit["name"])
		elif spirit["state"] == "outline" and east_burgeon:
			spirit["state"] = "visiting"
			lines.append("%s arrived! Met at bond tier I." % spirit["name"])
		elif spirit["state"] == "away" and spirit["name"] == "Ember Kit":
			spirit["state"] = "summoned"
			spirit["parades_left"] = 3
			lines.append("(Mock: Ember Kit summoned again for 3 parades.)")
	set_status("Parade %d passed. %s" % [parade, " ".join(lines)])
	_show_variant(variant_index)


func spirit_at(screen: Vector2) -> Dictionary:
	var best := {}
	var best_distance := 48.0
	for spirit: Dictionary in spirits:
		var node: Node3D = spirit.get("node")
		if node == null or not node.visible:
			continue
		var at := camera.unproject_position(node.global_position + Vector3(0, 0.45, 0))
		if at.distance_to(screen) < best_distance:
			best_distance = at.distance_to(screen)
			best = spirit
	return best


func screen_of(spirit: Dictionary, lift := 0.45) -> Vector2:
	var node: Node3D = spirit["node"]
	return camera.unproject_position(node.global_position + Vector3(0, lift, 0))


func set_status(text: String) -> void:
	status_label.text = text


func refresh() -> void:
	_rebuild_side()
	state_changed.emit()


func _build_world() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.05, 0.04, 0.12)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.55, 0.55, 0.7)
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 45
	add_child(camera)
	var azimuth := deg_to_rad(60.0)
	camera.position = Vector3(sin(azimuth), 0.0, cos(azimuth)) * 11.5 + Vector3(0, 11.0, 0)
	camera.look_at(Vector3(0.3, 0, 0.4), Vector3.UP)
	camera.h_offset = 2.2
	for hex: Vector2i in Data.realm_hexes():
		var prism := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.radial_segments = 6
		mesh.rings = 1
		mesh.top_radius = 0.95
		mesh.bottom_radius = 0.95
		mesh.height = Data.top_y(hex) + 1.0
		mesh.material = Data.material(Data.DOMAIN_COLOURS[Data.domain_of(hex)]
				.lightened(0.06 * ((hex.x * 3 + hex.y) % 3)))
		prism.mesh = mesh
		prism.rotation_degrees.y = 30
		add_child(prism)
		prism.position = Data.centre(hex) - Vector3(0, mesh.height / 2.0, 0)
	for side: String in Data.SHRINES:
		_add_marker(Data.SHRINES[side], Color(0.85, 0.85, 0.95), 0.7, "Shrine (%s)\n%s" % [side,
				"Moon Lily" if side == "east" else "Moss Plum"])
	_add_marker(Data.ALTAR, Color(0.6, 0.45, 0.85), 0.5, "Altar")


func _add_marker(hex: Vector2i, colour: Color, height: float, text: String) -> void:
	var pillar := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.28
	mesh.bottom_radius = 0.4
	mesh.height = height
	mesh.material = Data.material(colour)
	pillar.mesh = mesh
	add_child(pillar)
	pillar.position = Data.centre(hex) + Vector3(0, height / 2.0, 0)
	var tag := Label3D.new()
	tag.text = text
	tag.font_size = 40
	tag.pixel_size = 0.004
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Data.MUTED
	tag.position = Vector3(0, height / 2.0 + 0.35, 0)
	pillar.add_child(tag)


## Fresh bodies per variant, so each variant's decorations never leak into the next.
func _rebuild_bodies() -> void:
	for spirit: Dictionary in spirits:
		var old: Node3D = spirit.get("node")
		if old:
			old.queue_free()
		var node := Node3D.new()
		add_child(node)
		var body := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.2
		capsule.height = 0.7
		var alpha := 0.35 if spirit["state"] == "outline" else 1.0
		capsule.material = Data.material(spirit["colour"] if alpha == 1.0 else Data.OUTLINE_COLOUR,
				alpha)
		body.mesh = capsule
		body.name = "Body"
		body.position = Vector3(0, 0.35, 0)
		node.add_child(body)
		var eye := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.05
		sphere.height = 0.1
		sphere.material = Data.material(Color.BLACK, alpha)
		eye.mesh = sphere
		eye.position = Vector3(0, 0.5, -0.18)
		node.add_child(eye)
		var beside := Vector3(0.9, 0, 0.3) if spirit["state"] == "outline" else Vector3(0.45, 0, 0.45)
		node.position = Data.centre(spirit["home"]) + beside
		node.visible = spirit["state"] != "away"
		spirit["node"] = node


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	variant_host = Control.new()
	variant_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	variant_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(variant_host)
	var side := Data.panel(Color(0.08, 0.08, 0.12, 0.92), 0, 14)
	side.position = Vector2(1240, 0)
	side.size = Vector2(360, 900)
	ui.add_child(side)
	side_box = VBoxContainer.new()
	side_box.custom_minimum_size = Vector2(330, 0)
	side_box.add_theme_constant_override("separation", 6)
	side.add_child(side_box)
	status_label = Data.label(ui, "", 15, Data.GOLD)
	status_label.position = Vector2(20, 14)
	status_label.size = Vector2(1200, 24)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pill := Data.panel(Color(0.95, 0.95, 0.95), 22)
	pill.position = Vector2(330, 840)
	pill.custom_minimum_size = Vector2(580, 0)
	ui.add_child(pill)
	var row := HBoxContainer.new()
	pill.add_child(row)
	Data.button(row, "  ←  ", func() -> void: _show_variant(variant_index - 1))
	switcher_label = Label.new()
	switcher_label.add_theme_color_override("font_color", Color.BLACK)
	switcher_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	switcher_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(switcher_label)
	Data.button(row, "  →  ", func() -> void: _show_variant(variant_index + 1))


func _rebuild_side() -> void:
	for child in side_box.get_children():
		child.queue_free()
	Data.label(side_box, "Parade %d" % parade, 20)
	Data.button(side_box, "Pass a parade  (P)", pass_parade)
	var check := CheckBox.new()
	check.text = "East shrine: Wetland burgeon"
	check.button_pressed = east_burgeon
	check.toggled.connect(func(on: bool) -> void: east_burgeon = on)
	side_box.add_child(check)
	Data.label(side_box, "Gift stock", 17)
	var stock := PackedStringArray()
	for gift: String in gift_stock:
		stock.append("%s ×%d" % [gift, gift_stock[gift]])
	Data.label(side_box, ", ".join(stock), 13, Data.MUTED)
	Data.label(side_box, "Altar · Lustre tab (mock)", 17)
	for spirit: Dictionary in spirits:
		if present(spirit):
			Data.button(side_box, "Lustre with %s (%d left)" % [spirit["name"],
					lustres_left(spirit)], lustre_with.bind(spirit), lustres_left(spirit) <= 0)
	Data.label(side_box, "State", 17)
	for spirit: Dictionary in spirits:
		var line := Data.label(side_box, "%s: %s, %d pts (tier %s), gifted=%s, lustred=%d, known=%s" % [
				spirit["name"], spirit["state"], spirit["points"],
				Data.ROMAN[Data.tier_of(spirit["points"])], spirit["gifted"], spirit["lustred"],
				spirit["known"].keys()], 12, Data.MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(330, 0)


func _show_variant(index: int) -> void:
	variant_index = wrapi(index, 0, VARIANTS.size())
	if variant:
		variant.queue_free()
	_rebuild_bodies()
	variant = VARIANTS[variant_index].new()
	variant.set_anchors_preset(Control.PRESET_FULL_RECT)
	variant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	variant_host.add_child(variant)
	variant.setup(self)
	switcher_label.text = "PROTOTYPE  ·  " + VARIANT_NAMES[variant_index]
	refresh()
