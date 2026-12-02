extends GutTest
## The shared texture filter hints. The `common/*.gdshaderinc` files exist so the
## pixel-mosaic look cannot drift one material at a time -- Godot has no project-wide 3D
## texture filter, so the hint on the sampler is the only thing pinning it, and a hint
## declared in two shaders is a hint that will eventually disagree with itself.
##
## The consumer lists are the point of this file. A shader that samples albedo and declares
## its own sampler compiles, renders, and passes every other test in the suite while quietly
## filtering the board linearly, so nothing but this catches it.
##
## There are four includes rather than one because they have different consumers, and an
## include is only honest if every shader that takes it reads all of it: every textured mesh
## samples albedo; both faces of the board light themselves from a normal and an ORM map;
## only a riser carries the web of divine light; and only the board measures a hex.
## https://github.com/snackpackgames/cosmicparade/issues/163
## https://github.com/snackpackgames/cosmicparade/issues/165

const SAMPLER_INCLUDE := "res://common/surface_sampler.gdshaderinc"
const MAPS_INCLUDE := "res://common/surface_maps.gdshaderinc"
const EMISSION_INCLUDE := "res://common/surface_emission.gdshaderinc"
const SEAM_INCLUDE := "res://realm/board/hex_seam.gdshaderinc"
const LID := "res://realm/board/lid_surface.gdshader"
const RISER := "res://realm/board/riser_surface.gdshader"
## Which include declares which uniforms, and which shaders are allowed to include it.
const INCLUDES := {
	SAMPLER_INCLUDE:
	{
		"uniforms": ["albedo_texture"],
		"consumers": ["res://common/surface.gdshader", LID, RISER],
	},
	MAPS_INCLUDE:
	{
		"uniforms": ["normal_texture", "orm_texture"],
		"consumers": [LID, RISER],
	},
	EMISSION_INCLUDE: {"uniforms": ["emission_texture"], "consumers": [RISER]},
	SEAM_INCLUDE:
	{
		"uniforms":
		["uv_scale", "relief", "grout_width", "seam_color", "seam_darkening", "seam_floor"],
		"consumers": [LID, RISER],
	},
}


func test_every_filter_hint_is_declared_once_and_only_in_an_include() -> void:
	for include: String in INCLUDES:
		if include == SEAM_INCLUDE:
			# The only include that declares no sampler: a hex's measurements are numbers.
			continue
		assert_string_contains(FileAccess.get_file_as_string(include), "filter_")
		for path: String in INCLUDES[include]["consumers"]:
			var source := FileAccess.get_file_as_string(path)
			assert_string_contains(source, '#include "%s"' % include)
			# Any hint at all, not just the nearest-mipmap one: a consumer that declares a
			# linear filter for itself is the same drift, and reads as deliberate.
			assert_false(
				source.contains("filter_"),
				"%s declares a filter hint itself: the includes are the one source" % path
			)


func test_every_shader_that_includes_one_exposes_the_textures_it_samples() -> void:
	for include: String in INCLUDES:
		for path: String in INCLUDES[include]["consumers"]:
			var shader: Shader = load(path)
			var names: Array = RenderingServer.get_shader_parameter_list(shader.get_rid()).map(
				func(parameter: Dictionary) -> String: return parameter["name"]
			)
			for uniform: String in INCLUDES[include]["uniforms"]:
				assert_has(names, uniform, path)


## A tessera is a flat deliberate colour and interpolating two of them invents a third
## (`adr/0001`), so albedo and emission are filtered nearest. A normal and a roughness are
## quantities rather than colours, and interpolating those is simply correct.
func test_the_maps_that_carry_colour_are_filtered_differently_from_the_ones_that_do_not() -> void:
	for line: String in FileAccess.get_file_as_string(MAPS_INCLUDE).split("\n"):
		if line.begins_with("uniform"):
			assert_string_contains(line, "filter_linear_mipmap")
	for line: String in FileAccess.get_file_as_string(EMISSION_INCLUDE).split("\n"):
		if line.begins_with("uniform"):
			assert_string_contains(line, "filter_nearest_mipmap")
			assert_string_contains(line, "source_color")
