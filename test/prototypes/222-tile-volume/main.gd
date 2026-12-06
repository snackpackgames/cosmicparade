extends Node3D
## PROTOTYPE (#222) -- throwaway. How does a tile read as a 3D volume? Tiles lie flat, glazed
## front up, and a flip turns them over (#222, decided before building). Rules show as glyphs on
## the tile -- an action glyph for the effect, an event glyph in a dark badge for the trigger, a
## gold glyph for a lustre -- and the full describe() text sits beside it in UI. The clay back
## carries the owner's backstamp. Three variants of the volume itself, cycled with the bar or
## the arrow keys:
##
##   A -- thick slab: a chunky body; the glaze breaks to clay at the rim and drips down the
##        sides, leaving the foot bare, as real glazed ware does.
##   B -- thin tile with a domain rim: a thin body; a rim band shows the clay's domain colour
##        (split in two for a melded clay), the glaze is inset inside it.
##   C -- tesserae face: a mid body; the glaze face is laid as tesserae with clay-coloured grout,
##        the mosaic style made literal.
##   D -- the mix asked for after A-C: A's thick slab and drips, with B's domain rim on the face.
##
## A lustre is a narrow sheen band that keeps sweeping slowly across the face, so the base glaze
## and glyphs read clean wherever the band isn't. Only the gold lustre glyph stays put.
##
## Keys: Tab next tile, F flip, L lustre, A atmosphere, Q/E orbit, W/S zoom, arrows variant.
## The two thumbnails show the selected tile at the workbench's card size and the catalogue's
## card size (#221).

const Data := preload("res://data.gd")
const Tile := preload("res://tile.gd")
const VARIANT_NAMES := [
	"A: Thick slab, glaze drips over the rim",
	"B: Thin tile, domain rim",
	"C: Tesserae face",
	"D: Mix, A's slab and drips with B's domain rim",
]
const SPACE_RADIUS := 0.55
const SPACE_HEIGHT := 0.12
const HEXES := [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, -1),
	Vector2i(1, -1), Vector2i(-1, 0), Vector2i(0, 1),
]

var configs: Array = [
	{"clay": "ironstone", "glaze": "cobalt", "atmosphere": "reduction", "lustred": true,
		"owner": "star", "flipped": false},
	{"clay": "loam", "glaze": "copper", "atmosphere": "oxidation", "lustred": false,
		"owner": "moon", "flipped": false},
	{"clay": "bog", "glaze": "iron", "atmosphere": "oxidation", "lustred": false,
		"owner": "star", "flipped": false},
	{"clay": "riverbed", "glaze": "copper", "atmosphere": "reduction", "lustred": false,
		"owner": "moon", "flipped": true},
]
var tiles: Array = []
var selected := 0
var variant := 3
var orbit := 0.6
var distance := 5.5
var camera: Camera3D
var marker: MeshInstance3D
var info: Label
var switcher_label: Label
var thumbnails: Array = []


func _ready() -> void:
	_build_world()
	_build_board()
	_build_ui()
	_rebuild()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_capture(args[0])


func _process(_delta: float) -> void:
	camera.position = Vector3(sin(orbit), 1.1, cos(orbit)) * distance
	camera.look_at(Vector3(0, 0.2, 0.2))
	var tile: Node3D = tiles[selected]
	marker.position = Vector3(tile.position.x, SPACE_HEIGHT + 0.005, tile.position.z)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_TAB:
			selected = (selected + 1) % tiles.size()
			_refresh_ui()
		KEY_F:
			tiles[selected].flip()
			_refresh_ui()
		KEY_L:
			configs[selected]["lustred"] = not configs[selected]["lustred"]
			_rebuild()
		KEY_A:
			var atmosphere: String = configs[selected]["atmosphere"]
			configs[selected]["atmosphere"] = "reduction" if atmosphere == "oxidation" else "oxidation"
			_rebuild()
		KEY_Q:
			orbit -= 0.3
		KEY_E:
			orbit += 0.3
		KEY_W:
			distance = max(2.0, distance - 0.5)
		KEY_S:
			distance = min(10.0, distance + 0.5)
		KEY_LEFT:
			_set_variant(variant - 1)
		KEY_RIGHT:
			_set_variant(variant + 1)


func _set_variant(index: int) -> void:
	variant = wrapi(index, 0, VARIANT_NAMES.size())
	_rebuild()


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.05, 0.04, 0.12)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.42, 0.6)
	environment.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 40
	add_child(camera)


func _build_board() -> void:
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color(0.2, 0.2, 0.26)
	ground.roughness = 0.95
	for hex: Vector2i in HEXES:
		var space := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = SPACE_RADIUS * 0.97
		mesh.bottom_radius = SPACE_RADIUS * 0.97
		mesh.height = SPACE_HEIGHT
		mesh.radial_segments = 6
		mesh.rings = 1
		mesh.material = ground
		space.mesh = mesh
		space.position = _hex_position(hex) + Vector3(0, SPACE_HEIGHT / 2.0, 0)
		add_child(space)
	marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.5
	ring.outer_radius = 0.56
	ring.rings = 6
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.84, 0.4)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.84, 0.4)
	ring.material = glow
	marker.mesh = ring
	marker.scale = Vector3(1, 0.3, 1)
	add_child(marker)
	for index in configs.size():
		var tile: Node3D = Tile.new()
		tile.position = _hex_position(HEXES[index])
		add_child(tile)
		tiles.append(tile)


func _hex_position(hex: Vector2i) -> Vector3:
	var spacing := SPACE_RADIUS * 1.04
	var x := spacing * 1.5 * hex.x
	var z := spacing * sqrt(3.0) * (hex.y + hex.x / 2.0)
	return Vector3(x, 0, z)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(1170, 16)
	panel.custom_minimum_size = Vector2(414, 0)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(400, 0)
	info.add_theme_font_size_override("font_size", 14)
	box.add_child(info)
	var sizes := [Vector2i(240, 240), Vector2i(110, 110)]
	var row := HBoxContainer.new()
	box.add_child(row)
	for size: Vector2i in sizes:
		var container := SubViewportContainer.new()
		var viewport := SubViewport.new()
		viewport.size = size
		viewport.own_world_3d = true
		viewport.transparent_bg = false
		container.add_child(viewport)
		row.add_child(container)
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-55, 35, 0)
		viewport.add_child(light)
		var environment := WorldEnvironment.new()
		environment.environment = Environment.new()
		environment.environment.background_mode = Environment.BG_COLOR
		environment.environment.background_color = Color(0.12, 0.11, 0.18)
		environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.environment.ambient_light_color = Color(0.5, 0.48, 0.6)
		viewport.add_child(environment)
		var view := Camera3D.new()
		view.fov = 30
		view.position = Vector3(0, 1.6, 1.0)
		viewport.add_child(view)
		view.look_at(Vector3.ZERO)
		var tile: Node3D = Tile.new()
		viewport.add_child(tile)
		thumbnails.append(tile)
	var pill := PanelContainer.new()
	pill.position = Vector2(330, 836)
	pill.custom_minimum_size = Vector2(540, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.95, 0.95, 0.95)
	style.set_corner_radius_all(22)
	style.set_content_margin_all(8)
	pill.add_theme_stylebox_override("panel", style)
	layer.add_child(pill)
	var bar := HBoxContainer.new()
	pill.add_child(bar)
	var back := Button.new()
	back.text = "  ←  "
	back.pressed.connect(func() -> void: _set_variant(variant - 1))
	bar.add_child(back)
	switcher_label = Label.new()
	switcher_label.add_theme_color_override("font_color", Color.BLACK)
	switcher_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	switcher_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(switcher_label)
	var forward := Button.new()
	forward.text = "  →  "
	forward.pressed.connect(func() -> void: _set_variant(variant + 1))
	bar.add_child(forward)


func _rebuild() -> void:
	for index in tiles.size():
		var tile: Node3D = tiles[index]
		tile.configure(configs[index], variant)
		tile.position.y = SPACE_HEIGHT + tile.thickness() / 2.0
	switcher_label.text = "PROTOTYPE  ·  " + VARIANT_NAMES[variant]
	_refresh_ui()


func _refresh_ui() -> void:
	var config: Dictionary = configs[selected]
	for tile: Node3D in thumbnails:
		tile.configure(config.duplicate(), variant)
		tile.rotation.y = 0.0
	var text := Data.describe(config)
	var face_up := "back (bare clay)" if config["flipped"] else "front (glazed)"
	info.text = "\n".join([
		"Selected: " + text["name"],
		"Counts as: " + text["domains"] + "    Face up: " + face_up,
		"Owner backstamp: " + config["owner"],
		"",
		"FRONT · glazed\n" + text["front"],
		"",
		"BACK · bare clay\n" + text["back"],
		"",
		"Glyphs: effect bare · trigger in a dark badge · lustre gold.",
		"Tab next tile · F flip · L lustre · A atmosphere · Q/E orbit · W/S zoom · ←/→ variant",
		"Thumbnails: workbench card size, catalogue card size.",
	])


## Writes renders of every variant to `directory`, then quits. Used to check the prototype.
func _capture(directory: String) -> void:
	for index in VARIANT_NAMES.size():
		_set_variant(index)
		await _frames(8)
		_save(directory, "%d_board" % index)
		distance = 2.4
		await _frames(4)
		_save(directory, "%d_close" % index)
		tiles[selected].flip()
		configs[selected]["flipped"] = tiles[selected].flipped
		_refresh_ui()
		await get_tree().create_timer(1.2).timeout
		_save(directory, "%d_flipped" % index)
		tiles[selected].flip()
		await get_tree().create_timer(1.2).timeout
		distance = 5.5
	distance = 2.4
	for frame in 14:
		await get_tree().create_timer(0.25).timeout
		_save(directory, "wash_%02d" % frame)
	get_tree().quit()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _save(directory: String, name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [directory, name])
