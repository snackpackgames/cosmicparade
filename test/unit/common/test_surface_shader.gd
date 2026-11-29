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
## There are two includes rather than one because they have different consumers: every
## textured mesh samples albedo, but only the board samples the cobble's other three maps,
## and folding them together would hand every furniture material three parameters it never
## reads.
## https://github.com/snackpackgames/cosmicparade/issues/163
## https://github.com/snackpackgames/cosmicparade/issues/165

const SAMPLER_INCLUDE := "res://common/surface_sampler.gdshaderinc"
const MAPS_INCLUDE := "res://common/surface_maps.gdshaderinc"
## Which include declares which uniforms, and which shaders are allowed to include it.
const INCLUDES := {
	SAMPLER_INCLUDE:
	{
		"uniforms": ["albedo_texture"],
		"consumers": ["res://common/surface.gdshader", "res://realm/hex_surface.gdshader"],
	},
	MAPS_INCLUDE:
	{
		"uniforms": ["normal_texture", "orm_texture", "emission_texture"],
		"consumers": ["res://realm/hex_surface.gdshader"],
	},
}


func test_every_filter_hint_is_declared_once_and_only_in_an_include() -> void:
	for include: String in INCLUDES:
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
	var source := FileAccess.get_file_as_string(MAPS_INCLUDE)
	for line: String in source.split("\n"):
		if not line.begins_with("uniform"):
			continue
		if line.contains("emission_texture"):
			assert_string_contains(line, "filter_nearest_mipmap")
			assert_string_contains(line, "source_color")
		else:
			assert_string_contains(line, "filter_linear_mipmap")
