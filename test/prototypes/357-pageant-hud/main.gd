extends Node3D
## PROTOTYPE (#357) -- throwaway. What should the solo pageant's camera and HUD look like? A mock
## pageant (pageant.gd) on the radius-3 3.4.6.4 ground, playable, under three HUD layouts:
##
##   A -- Frame: readouts along the top edge, demands down the left, the draw along the bottom.
##   B -- Sidebar: everything in one panel on the right; the ground sits left of centre.
##   C -- Minimal: a cleanse ring and score up top, demand chips, the draw as a fan.
##
## Click a drawn tile to carry it, click an empty hex to place it (right-click drops it). The
## ground previews the shapes a placement would light. Tab cycles the HUD, C the camera, B the
## blight's next-step marks. Run with a directory argument to capture screenshots and quit.

const Pageant := preload("res://pageant.gd")
const Hud := preload("res://hud.gd")
const DOMAIN_COLOURS := {
	"Forest": Color("3f9b4a"), "Flame": Color("e8682a"),
	"Wetland": Color("2a9fb0"), "Grassland": Color("d8c040"),
}
const MELD := Color("d070ff")
const CAMERAS := ["fixed angled", "fixed top-down", "orbit (Q/E, wheel)"]
const TOP := 0.2

var pageant: Pageant
var hud: Hud
var camera: Camera3D
var board: Node3D
var popups: Node3D
var camera_mode := 0
var yaw := 0.0
var distance := 17.0
var selected := -1
var hovered := -1
var show_next_blight := true


func _ready() -> void:
	_build_world()
	hud = Hud.new()
	add_child(hud)
	hud.card_chosen.connect(_choose)
	hud.pass_pressed.connect(func(): _act(func(): pageant.pass_turn()))
	hud.withdraw_pressed.connect(func(): _act(func(): pageant.withdraw()))
	hud.sail_home.connect(_new_pageant)
	hud.variant_changed.connect(func(_v): _place_camera())
	_new_pageant()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_capture(args[0])


func _new_pageant() -> void:
	pageant = Pageant.new(randi())
	pageant.changed.connect(_refresh)
	pageant.paid.connect(_popup)
	selected = -1
	pageant.start_round()


func _act(action: Callable) -> void:
	if pageant.outcome != "":
		return
	selected = -1
	action.call()


func _choose(card: int) -> void:
	selected = -1 if selected == card else card
	_refresh()


func _refresh() -> void:
	hud.refresh(pageant, selected, CAMERAS[camera_mode])
	_redraw()


# --- input ---------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_TAB: hud.set_variant(hud.variant + 1)
			KEY_C:
				camera_mode = (camera_mode + 1) % CAMERAS.size()
				_place_camera()
			KEY_B: show_next_blight = not show_next_blight
			KEY_Q: yaw -= PI / 12.0 if camera_mode == 2 else 0.0
			KEY_E: yaw += PI / 12.0 if camera_mode == 2 else 0.0
			KEY_ESCAPE: selected = -1
			_: return
		_place_camera()
		_refresh()
	var button := event as InputEventMouseButton
	if button and button.pressed:
		if camera_mode == 2 and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(9.0, distance - 1.0)
			_place_camera()
		elif camera_mode == 2 and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(30.0, distance + 1.0)
			_place_camera()
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			selected = -1
			_refresh()
		elif button.button_index == MOUSE_BUTTON_LEFT and selected >= 0:
			var hex := _pick(button.position)
			if hex >= 0 and pageant.spaces[hex]["kind"] == "hex" \
					and pageant.spaces[hex]["tile"] == "":
				var card := selected
				selected = -1
				pageant.place(card, hex)
	var motion := event as InputEventMouseMotion
	if motion:
		var picked := _pick(motion.position)
		if picked != hovered:
			hovered = picked
			if selected >= 0:
				_redraw()


# --- drawing -------------------------------------------------------------------------------------

func _redraw() -> void:
	for child in board.get_children():
		child.queue_free()
	var preview := {}
	var ghost := -1
	if selected >= 0 and hovered >= 0 and pageant.spaces[hovered]["kind"] == "hex" \
			and pageant.spaces[hovered]["tile"] == "":
		ghost = hovered
		var before := _fusions()
		pageant.spaces[ghost]["tile"] = pageant.drawn[selected]
		for index in _fusions():
			if not before.has(index):
				preview[index] = true
		var cleansing := {}
		for hex in pageant.hexes:
			if pageant.spaces[hex]["blight"] and not pageant.domains_on(hex).is_empty():
				cleansing[hex] = true
		preview.merge(cleansing)
		pageant.spaces[ghost]["tile"] = ""
	var fusions := _fusions()
	var next: Array[int] = pageant.next_blight() if show_next_blight else []
	for index in pageant.spaces.size():
		var space: Dictionary = pageant.spaces[index]
		var colour := Color("8a8478") if space["kind"] == "hex" else Color("a49c8c")
		var glow := Color.BLACK
		if space["blight"]:
			colour = Color("1c1a12")
			glow = Color("3a4a10") * 0.5
		elif fusions.has(index):
			colour = _fusion_colour(index, fusions[index])
			glow = colour * 0.7
		elif space["kind"] == "hex":
			var on := pageant.domains_on(index)
			for domain in on:
				colour = colour.lerp(DOMAIN_COLOURS[domain], 0.3 / on.size() + 0.1)
		if index in next:
			colour = colour.lerp(Color("b04020"), 0.55)
			glow = Color("601808")
		if preview.has(index):
			colour = colour.lerp(Color.WHITE, 0.45)
			glow = Color("fff4c0") * 0.6
		_prism(space["points"], space["centre"], 0.93, 0.0, TOP, colour, glow)
		var tile: String = space["tile"]
		if index == ghost:
			tile = pageant.drawn[selected]
		if tile != "":
			var tile_colour: Color = DOMAIN_COLOURS[tile]
			if index == ghost:
				tile_colour = tile_colour.lerp(Color.WHITE, 0.35)
			_prism(space["points"], space["centre"], 0.7, TOP, TOP + 0.18, tile_colour,
					tile_colour * 0.25)


func _fusions() -> Dictionary:
	var found := {}
	for index in pageant.spaces.size():
		var space: Dictionary = pageant.spaces[index]
		if space["kind"] != "hex" and not space["hexes"].is_empty():
			var fusion := pageant.fusion_of(index)
			if fusion != "":
				found[index] = fusion
	return found


func _fusion_colour(index: int, fusion: String) -> Color:
	if fusion == "meld":
		return MELD
	var first: int = pageant.spaces[index]["hexes"][0]
	return DOMAIN_COLOURS[pageant.spaces[first]["tile"]].lightened(0.35)


func _prism(points: PackedVector2Array, centre: Vector2, inset: float, bottom: float, top: float,
		colour: Color, glow: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := PackedVector2Array()
	for point in points:
		ring.append(centre + (point - centre) * inset)
	for k in ring.size():
		var a := ring[k]
		var b := ring[(k + 1) % ring.size()]
		for corner in [Vector3(centre.x, top, centre.y), Vector3(a.x, top, a.y),
				Vector3(b.x, top, b.y), Vector3(a.x, top, a.y), Vector3(b.x, top, b.y),
				Vector3(b.x, bottom, b.y), Vector3(a.x, top, a.y), Vector3(b.x, bottom, b.y),
				Vector3(a.x, bottom, a.y)]:
			tool.add_vertex(corner)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.8
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	mesh.material_override = material
	board.add_child(mesh)


## "+2 Meld" rising off the shape that paid.
func _popup(centre: Vector2, label: String, points: int) -> void:
	var text := Label3D.new()
	text.text = "+%d %s" % [points, label]
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.font_size = 56
	text.outline_size = 12
	text.modulate = Color("fff0a0")
	text.no_depth_test = true
	text.position = Vector3(centre.x, 0.8, centre.y)
	popups.add_child(text)
	var tween := create_tween().set_parallel()
	tween.tween_property(text, "position:y", 2.4, 1.6)
	tween.tween_property(text, "modulate:a", 0.0, 1.6).set_delay(0.6)
	tween.chain().tween_callback(text.queue_free)


func _pick(screen: Vector2) -> int:
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	if absf(direction.y) < 0.001:
		return -1
	var hit := origin + direction * ((TOP - origin.y) / direction.y)
	for index in pageant.spaces.size():
		if Geometry2D.is_point_in_polygon(Vector2(hit.x, hit.z), pageant.spaces[index]["points"]):
			return index
	return -1


# --- world and camera ----------------------------------------------------------------------------

func _build_world() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("120c24")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("8080a0")
	environment.environment.ambient_light_energy = 0.6
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	board = Node3D.new()
	add_child(board)
	popups = Node3D.new()
	add_child(popups)


## Fixed views frame the whole ground; the sidebar layout shifts the frame left of centre.
func _place_camera() -> void:
	var top_down := camera_mode == 1
	var pitch := deg_to_rad(89.0 if top_down else 55.0)
	var reach := distance if camera_mode == 2 else (19.0 if top_down else 20.0)
	var turn := yaw if camera_mode == 2 else 0.0
	camera.position = Vector3(sin(turn) * cos(pitch), sin(pitch), cos(turn) * cos(pitch)) * reach
	var up := Vector3(-sin(turn), 0, -cos(turn)) if top_down else Vector3.UP
	camera.look_at(Vector3(0, 0, 1.2 if not top_down else 0.0), up)
	camera.h_offset = 2.6 if hud.variant == 1 else 0.0


# --- capture -------------------------------------------------------------------------------------

## Plays five rounds by a simple rule, renders each layout, a carry preview, the results, quits.
func _capture(directory: String) -> void:
	pageant = Pageant.new(7)
	pageant.changed.connect(_refresh)
	pageant.paid.connect(_popup)
	pageant.start_round()
	for i in 5:
		pageant.place(0, _auto_hex())
	await get_tree().create_timer(2.0).timeout
	for index in 3:
		hud.set_variant(index)
		_place_camera()
		_refresh()
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_png("%s/hud_%s.png" % [directory, "abc"[index]])
	hud.set_variant(0)
	_place_camera()
	selected = 1
	hovered = _auto_hex()
	_refresh()
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("%s/carry_preview.png" % directory)
	selected = -1
	pageant.place(0, _auto_hex())
	await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_png("%s/popups.png" % directory)
	pageant.withdraw()
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("%s/results.png" % directory)
	get_tree().quit()


## The empty hex with the most tiled neighbours, nearest the centre.
func _auto_hex() -> int:
	var best := -1
	var best_value := -INF
	for hex in pageant.hexes:
		if pageant.spaces[hex]["tile"] != "":
			continue
		var tiled: int = pageant.spaces[hex]["lattice"].filter(
				func(o): return pageant.spaces[o]["tile"] != "").size()
		var value: float = tiled * 10.0 - pageant.spaces[hex]["centre"].length()
		if value > best_value:
			best_value = value
			best = hex
	return best
