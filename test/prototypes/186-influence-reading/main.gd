extends Node3D
## PROTOTYPE (#186) -- throwaway. How do influence and biome ground read on the realm's raised
## terrain? Three reading layers on one hand-laid board, each toggled independently -- the
## player picks which are on (#186), from busy-while-placing to cinematic:
##
##   1  A "lid glaze"     -- the effect tints the lid's tesserae and a glaze of space dust swirls
##                           over them. Risers stay bare cobble.
##   2  B "walls carry it" -- the lid stays bare stone; the divine web in each riser burns in the
##                           effect's colour, so a stack says what it is from the side.
##   3  C "seam lines"    -- only the hex seam takes the effect's colour. Tesserae stay bare.
##
## 1/2/3 toggle A/B/C. Biome ground (#182) is independent of them: interior hexes wear a mosaic
## ground cover over the lid. `C` hides the covers to compare; Left/Right orbit; `R` resets.
##
## `-- render <dir>` writes a frame per combination (and a reverse angle of each) and quits.

const RADIUS := 4
const STEP_RATIO := 0.35
const BASE_Y := -2.0
## Copied from `realm/realm.tscn`, which is the point: a reading that works at a convenient test
## camera and not at the game's is no evidence.
const CAMERA_TRANSFORM := Transform3D(
	Vector3(0.819152, 0, -0.573576),
	Vector3(-0.3687, 0.766044, -0.52654),
	Vector3(0.43944, 0.642788, 0.627507),
	Vector3(4.4, 8, 7.5)
)
const SUN_TRANSFORM := Transform3D(
	Vector3(0.788011, 0, 0.615662),
	Vector3(0.44287, 0.694658, -0.566848),
	Vector3(-0.427674, 0.71934, 0.547398),
	Vector3(0, 5, 0)
)
const FILL_TRANSFORM := Transform3D(
	Vector3(-0.788011, 0, -0.615661),
	Vector3(-0.19025, 0.951057, 0.243509),
	Vector3(0.585529, 0.309017, -0.749443),
	Vector3(0, 5, 0)
)
const LAYER_NAMES := ["A lid glaze", "B walls", "C seams"]
## What `render` writes: none, each alone, and all three.
const RENDERED := {"none": 0, "A": 1, "B": 2, "C": 4, "ABC": 7}
## Placeholder authored colours, one per effect. The fused one is its own colour, not a mix of
## forest and flame (adr/0004).
const EFFECTS := {
	"ember grove (forest+flame)": Color(0.95, 0.3, 0.8),
	"grassland": Color(0.7, 0.9, 0.25),
	"wetland": Color(0.2, 0.6, 0.95),
	"stone": Color(0.65, 0.55, 1.0),
}
## Each biome's two cover colours. Stone has none here because its stack has no interior.
const COVERS := {
	"ember grove (forest+flame)": [Color(0.18, 0.4, 0.2), Color(0.8, 0.38, 0.12)],
	"grassland": [Color(0.5, 0.68, 0.22), Color(0.78, 0.8, 0.36)],
	"wetland": [Color(0.15, 0.33, 0.42), Color(0.32, 0.58, 0.58)],
}

var _layers := 7
var _covers_on := true
var _yaw := 0.0
var _camera: Camera3D
var _label: Label
var _materials: Array[ShaderMaterial] = []
var _covers: Array[MeshInstance3D] = []
## hex -> [effect name, depth]. Bare hexes are absent.
var _influence := {}


func _ready() -> void:
	_lay_out_influence()
	_add_environment()
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.current = true
	_place_camera()
	_add_light(SUN_TRANSFORM, Color.WHITE, 1.7, true)
	_add_light(FILL_TRANSFORM, Color(0.72, 0.78, 1.0), 0.45, false)
	_build_board()
	_add_label()
	_apply()
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() >= 2 and arguments[0] == "render":
		await _render_all(arguments[1])


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1, KEY_2, KEY_3:
			_layers ^= 1 << (key.keycode - KEY_1)
		KEY_C:
			_covers_on = not _covers_on
		KEY_LEFT:
			_yaw -= 30.0
		KEY_RIGHT:
			_yaw += 30.0
		KEY_R:
			_yaw = 0.0
	_place_camera()
	_apply()


## The hand-laid board. Four regions:
##   * ember grove, a fused region of 12 hexes whose three interior hexes stand at depths 2, 1
##     and 1 -- a biome spanning several riser depths -- behind the stone stack from the camera;
##   * grassland, single-domain, 12 hexes, two interior at depths 1 and 0;
##   * wetland, a single flat zone of 7 hexes, one interior;
##   * stone, a burgeon stack in front, its centre at the depth-4 ceiling. The ceiling hex is
##     its own region (adr/0017), so the stack has no interior and shows only its effect.
func _lay_out_influence() -> void:
	_region("ember grove (forest+flame)",
			[Vector2i(-1, -1), Vector2i(-2, -1), Vector2i(-1, -2)], [2, 1, 1])
	_region("grassland", [Vector2i(2, -2), Vector2i(3, -2)], [1, 0])
	_region("wetland", [Vector2i(-3, 3)], [0])
	_region("stone", [Vector2i(1, 1)], [4])
	var stone_ring := [3, 3, 2, 3, 2, 3]
	var neighbors := HexCoordinates.neighbors(Vector2i(1, 1))
	for i in neighbors.size():
		_influence[neighbors[i]] = ["stone", stone_ring[i]]


## Discs of radius 1 around each centre, the ring at depth 0 and each centre at its own depth.
func _region(effect: String, centres: Array[Vector2i], depths: Array[int]) -> void:
	for centre in centres:
		for hex in HexCoordinates.disc(centre, 1):
			if not _influence.has(hex):
				_influence[hex] = [effect, 0]
	for i in centres.size():
		_influence[centres[i]] = [effect, depths[i]]


## The region key adr/0017 implies: the effect, split at the depth-4 contour.
func _region_key(hex: Vector2i) -> String:
	if not _influence.has(hex):
		return ""
	var entry: Array = _influence[hex]
	return "%s@%s" % [entry[0], "ceiling" if entry[1] == 4 else "below"]


## Strict interior, clipped to the board (#182): every neighbour on the board and in the region.
func _is_interior(hex: Vector2i) -> bool:
	var key := _region_key(hex)
	if key == "":
		return false
	for neighbor in HexCoordinates.neighbors(hex):
		if HexCoordinates.distance(neighbor, Vector2i.ZERO) > RADIUS:
			return false
		if _region_key(neighbor) != key:
			return false
	return true


func _build_board() -> void:
	var lid_mesh: ArrayMesh = load("res://hex_lid.res")
	var riser_mesh: ArrayMesh = load("res://hex_riser.res")
	var lid_inradius := lid_mesh.get_aabb().size.x * 0.5 * sqrt(3.0) / 2.0
	var lid_material := _lid_material(lid_inradius)
	var riser_material := _riser_material()
	var cover_material := _cover_material(lid_inradius)
	_materials = [lid_material, riser_material, cover_material]

	for hex in HexCoordinates.disc(Vector2i.ZERO, RADIUS):
		var entry: Array = _influence.get(hex, ["", 0])
		var effect: String = entry[0]
		var depth: int = entry[1]
		var space := Node3D.new()
		add_child(space)
		var top := depth * STEP_RATIO * HexCoordinates.CIRCUMRADIUS
		space.position = HexCoordinates.center_of(hex) + Vector3(0.0, top, 0.0)

		var lid := _mesh_child(space, "Lid", lid_mesh, lid_material)
		var riser := _mesh_child(space, "Riser", riser_mesh, riser_material)
		riser.scale.y = top - BASE_Y
		var faces: Array[MeshInstance3D] = [lid, riser]
		if _is_interior(hex):
			var cover := _mesh_child(space, "GroundCover", lid_mesh, cover_material)
			cover.position.y = 0.004
			cover.set_instance_shader_parameter("cover_a", COVERS[effect][0])
			cover.set_instance_shader_parameter("cover_b", COVERS[effect][1])
			_covers.append(cover)
			faces.append(cover)
		if effect == "":
			continue
		for face in faces:
			face.set_instance_shader_parameter("domain_color", EFFECTS[effect])
			face.set_instance_shader_parameter("influence", 0.55 + 0.1125 * depth)
			face.set_instance_shader_parameter("ceiling", 1.0 if depth == 4 else 0.0)


func _mesh_child(
	parent: Node3D, child_name: String, mesh: Mesh, material: Material
) -> MeshInstance3D:
	var child := MeshInstance3D.new()
	child.name = child_name
	child.mesh = mesh
	child.material_override = material
	parent.add_child(child)
	return child


func _apply() -> void:
	for material in _materials:
		material.set_shader_parameter("layers", _layers)
	for cover in _covers:
		cover.visible = _covers_on
	_label.text = (
		"layers: %s   |   covers %s   |   yaw %d\n"
		% [_layer_text(), "on" if _covers_on else "off", int(_yaw)]
		+ "1/2/3 toggle A/B/C   C covers   Left/Right orbit   R reset\n"
		+ "ember grove = pink (fused, interior at depths 2/1/1)   grassland = lime   "
		+ "wetland = blue   stone = violet stack, centre at the depth-4 ceiling"
	)


func _layer_text() -> String:
	var names: Array[String] = []
	for i in LAYER_NAMES.size():
		if _layers & (1 << i):
			names.append(LAYER_NAMES[i])
	return "none" if names.is_empty() else " + ".join(names)


func _place_camera() -> void:
	_camera.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(_yaw)), Vector3.ZERO) \
			* CAMERA_TRANSFORM


func _render_all(directory: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	for combination: String in RENDERED:
		for yaw in [0.0, 180.0]:
			_layers = RENDERED[combination]
			_yaw = yaw
			_place_camera()
			_apply()
			for i in 4:
				await RenderingServer.frame_post_draw
			var path := "%s/layers_%s_yaw%d.png" % [directory, combination, int(yaw)]
			get_viewport().get_texture().get_image().save_png(path)
			print("wrote ", path)
	get_tree().quit()


func _lid_material(lid_inradius: float) -> ShaderMaterial:
	var material := _board_material("res://lid.gdshader", "ground", 0.25)
	material.set_shader_parameter("grout_width", 0.04)
	material.set_shader_parameter("hex_inradius", lid_inradius)
	material.set_shader_parameter("seam_floor", 0.3)
	material.set_shader_parameter("seam_rock_occlusion", 0.85)
	return material


func _riser_material() -> ShaderMaterial:
	var material := _board_material("res://riser.gdshader", "cobble", 0.5)
	material.set_shader_parameter("emission_texture", load("res://cobble_emission.png"))
	material.set_shader_parameter("grout_width", 0.09)
	material.set_shader_parameter("hex_circumradius", HexCoordinates.CIRCUMRADIUS)
	material.set_shader_parameter("seam_floor", 0.055)
	material.set_shader_parameter("divine_energy", 1.0)
	material.set_shader_parameter("seam_energy", 2.2)
	return material


func _cover_material(lid_inradius: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://cover.gdshader")
	material.set_shader_parameter("grout_width", 0.04)
	material.set_shader_parameter("hex_inradius", lid_inradius)
	material.set_shader_parameter("seam_color", Color(0.35, 0.85, 1.0))
	material.set_shader_parameter("seam_floor", 0.3)
	material.set_shader_parameter("seam_darkening", 0.22)
	return material


## What `BoardMaterial._board_material` sets, with the game's numbers copied in.
func _board_material(shader: String, bake: String, uv_scale: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(shader)
	material.set_shader_parameter("albedo_texture", load("res://%s_albedo.png" % bake))
	material.set_shader_parameter("normal_texture", load("res://%s_normal.png" % bake))
	material.set_shader_parameter("orm_texture", load("res://%s_orm.png" % bake))
	material.set_shader_parameter("uv_scale", uv_scale)
	material.set_shader_parameter("relief", 1.0)
	material.set_shader_parameter("seam_color", Color(0.35, 0.85, 1.0))
	material.set_shader_parameter("seam_darkening", 0.22)
	return material


func _add_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.05, 0.04, 0.12)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.6, 0.6, 0.75)
	environment.ambient_light_energy = 0.45
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.1
	environment.glow_hdr_threshold = 0.85
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)


func _add_light(placement: Transform3D, color: Color, energy: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.transform = placement
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadows
	add_child(light)


func _add_label() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)
