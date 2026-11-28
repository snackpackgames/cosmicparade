extends GutTest
## The shared texture filter hint. `common/surface_sampler.gdshaderinc` exists so the
## pixel-mosaic look cannot drift one material at a time -- Godot has no project-wide 3D
## texture filter, so the hint on the sampler is the only thing pinning it, and a hint
## declared in two shaders is a hint that will eventually disagree with itself.
##
## The consumer list is the point of this file. A shader that samples albedo and declares its
## own sampler compiles, renders, and passes every other test in the suite while quietly
## filtering the board linearly, so nothing but this catches it.
## https://github.com/snackpackgames/cosmicparade/issues/163

const INCLUDE_PATH := "res://common/surface_sampler.gdshaderinc"
const CONSUMERS := [
	"res://common/surface.gdshader",
	"res://realm/hex_surface.gdshader",
]


func test_the_filter_hint_is_declared_once_and_only_in_the_include() -> void:
	assert_string_contains(FileAccess.get_file_as_string(INCLUDE_PATH), "filter_nearest_mipmap")
	for path: String in CONSUMERS:
		var source := FileAccess.get_file_as_string(path)
		assert_string_contains(source, '#include "%s"' % INCLUDE_PATH)
		assert_false(
			source.contains("filter_nearest_mipmap"),
			"%s declares the hint itself: the include is the one source of truth" % path
		)


func test_every_shader_that_includes_it_exposes_the_texture_it_samples() -> void:
	for path: String in CONSUMERS:
		var shader: Shader = load(path)
		var names: Array = RenderingServer.get_shader_parameter_list(shader.get_rid()).map(
			func(parameter: Dictionary) -> String: return parameter["name"]
		)
		assert_has(names, "albedo_texture", path)
