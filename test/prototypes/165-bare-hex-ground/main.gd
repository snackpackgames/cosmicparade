extends Node3D
## Renders a stepped hex plateau wearing the bare-ground material, at the realm's own camera,
## lights and environment, and saves the frame.
##
## `godot --path . --resolution 1600x900 main.tscn -- loamy`
##
## The framing is copied from `realm/realm.tscn` and is the point: a ground that reads at a
## test camera and not at the game's is no evidence at all.

const SIZE := Vector2i(1600, 900)
const SHADER := preload("res://surface.gdshader")
const HEX_SPACE := preload("res://hex_space.tscn")
## How far the plateau reaches, in hexes, matching `RealmGeometry`'s opening core radius.
const RADIUS := 3

# Copied from realm.tscn, so what is photographed is the framing the game has. A
# Transform3D literal in a .tscn is written row by row, while the GDScript constructor
# takes the basis column by column -- these are the columns, which is the transpose of
# what the scene file shows. Feeding it the rows points the camera the other way and
# renders an empty sky, which is exactly what it did.
const CAMERA_TRANSFORM := Transform3D(
	Vector3(0.819152, 0.0, -0.573576),
	Vector3(-0.3687, 0.766044, -0.52654),
	Vector3(0.43944, 0.642788, 0.627507),
	Vector3(4.4, 8.0, 7.5),
)
const SUN_TRANSFORM := Transform3D(
	Vector3(0.788011, 0.0, 0.615662),
	Vector3(0.44287, 0.694658, -0.566848),
	Vector3(-0.427674, 0.71934, 0.547398),
	Vector3(0.0, 5.0, 0.0),
)
const FILL_TRANSFORM := Transform3D(
	Vector3(-0.788011, 0.0, -0.615661),
	Vector3(-0.19025, 0.951057, 0.243509),
	Vector3(0.585529, 0.309017, -0.749443),
	Vector3(0.0, 5.0, 0.0),
)

## The lid's look, as the spike settled it. Moss is decided by how far proud of the loam a
## fragment stands -- baked into the lid's `orm.g` -- and not by where the sun is.
const MOSS_COLOR := Color(0.23, 0.40, 0.23)
const MOSS_CREST_START := 0.50
const MOSS_CREST_END := 0.92
const MOSS_ROUGHNESS := 0.95
const ROCK_ROUGHNESS := 0.62
const LOAM_ROUGHNESS := 0.93
## The lid's hex boundary carries no emission web behind it, so its floor is the whole of its
## light. The riser keeps the much smaller `SEAM_FLOOR`: there, the web is what burns.
const LID_SEAM_FLOOR := 0.3
const SEAM_FLOOR := 0.055
const SEAM_COLOR := Color(0.35, 0.85, 1.0)
const DIVINE_ENERGY := 1.0
const SEAM_ENERGY := 2.2
const SEAM_DARKENING := 0.22
const RELIEF := 1.0
const UV_SCALE := 0.5
const GROUT_WIDTH := 0.04
const RISER_GROUT_WIDTH := 0.09


func _ready() -> void:
	var variant := "loamy"
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() > 0:
		variant = arguments[0]
	if not ResourceLoader.exists("res://%s_albedo.png" % variant):
		push_error(
			(
				"no maps for '%s'. Only the approved loamy set is kept here; "
				+ "render_stony.png and render_mixed.png are what the others left behind."
			)
			% variant
		)
		get_tree().quit(1)
		return
	DisplayServer.window_set_size(SIZE)

	_add_environment()
	var camera := Camera3D.new()
	camera.transform = CAMERA_TRANSFORM
	add_child(camera)
	camera.current = true
	var sun := _add_light(SUN_TRANSFORM, Color.WHITE, 1.7, true)
	_add_light(FILL_TRANSFORM, Color(0.72, 0.78, 1.0), 0.45, false)

	var material := _material(variant)
	for hex: Vector2i in _hexes():
		var space: HexSpace = HEX_SPACE.instantiate()
		add_child(space)
		space.configure(hex, material)
		# A stepped plateau: two riser heights and the board's own rim, so one frame carries
		# every surface the shader has to answer for.
		var distance := HexCoordinates.distance(hex, Vector2i.ZERO)
		space.set_depth(2 if distance <= 1 else (1 if distance == 2 else 0))

	# Three frames: the first presents nothing, and the texture streams in on the second.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("res://render_%s.png" % variant)
	print("wrote render_%s.png, sun toward %v" % [variant, sun.global_transform.basis.z])
	get_tree().quit()


## Every hex within `RADIUS` of the origin, which is what `RealmGeometry` would have handed
## over. Built here so the prototype needs no copy of the wing vocabulary behind it.
func _hexes() -> Array[Vector2i]:
	var hexes: Array[Vector2i] = []
	for q in range(-RADIUS, RADIUS + 1):
		for r in range(-RADIUS, RADIUS + 1):
			var hex := Vector2i(q, r)
			if HexCoordinates.distance(hex, Vector2i.ZERO) <= RADIUS:
				hexes.append(hex)
	return hexes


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


func _add_light(
	placement: Transform3D, color: Color, energy: float, shadows: bool
) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.transform = placement
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadows
	add_child(light)
	return light


func _material(variant: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	# The riser keeps the committed cobble: a wall is the rock cut open, a lid is the rock
	# weathered, and both are the same stone.
	material.set_shader_parameter("albedo_texture", load("res://cobble_albedo.png"))
	material.set_shader_parameter("normal_texture", load("res://cobble_normal.png"))
	material.set_shader_parameter("orm_texture", load("res://cobble_orm.png"))
	material.set_shader_parameter("emission_texture", load("res://cobble_emission.png"))
	var lid := "res://%s_%%s.png" % variant
	material.set_shader_parameter("lid_albedo_texture", load(lid % "albedo"))
	material.set_shader_parameter("lid_normal_texture", load(lid % "normal"))
	material.set_shader_parameter("lid_orm_texture", load(lid % "orm"))

	material.set_shader_parameter("moss_color", MOSS_COLOR)
	material.set_shader_parameter("moss_roughness", MOSS_ROUGHNESS)
	material.set_shader_parameter("moss_crest_start", MOSS_CREST_START)
	material.set_shader_parameter("moss_crest_end", MOSS_CREST_END)
	material.set_shader_parameter("rock_roughness", ROCK_ROUGHNESS)
	material.set_shader_parameter("loam_roughness", LOAM_ROUGHNESS)
	material.set_shader_parameter("lid_seam_floor", LID_SEAM_FLOOR)

	material.set_shader_parameter("uv_scale", UV_SCALE)
	# The lid tiles over four world units where the riser tiles over two, so the chunk layout
	# does not stamp once per hex.
	material.set_shader_parameter("lid_uv_scale", UV_SCALE * 0.5)
	material.set_shader_parameter("relief", RELIEF)
	material.set_shader_parameter(
		"hex_inradius", HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0
	)
	material.set_shader_parameter("hex_circumradius", HexCoordinates.CIRCUMRADIUS)
	material.set_shader_parameter("grout_width", GROUT_WIDTH)
	material.set_shader_parameter("riser_grout_width", RISER_GROUT_WIDTH)
	material.set_shader_parameter("seam_color", SEAM_COLOR)
	material.set_shader_parameter("divine_energy", DIVINE_ENERGY)
	material.set_shader_parameter("seam_energy", SEAM_ENERGY)
	material.set_shader_parameter("seam_floor", SEAM_FLOOR)
	material.set_shader_parameter("seam_darkening", SEAM_DARKENING)
	return material
