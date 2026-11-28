extends GutTest
## The shared surface shader's texture filter hint. `common/surface.gdshader` exists so the
## pixel-mosaic look cannot drift one material at a time -- Godot has no project-wide 3D
## texture filter -- and the realm's own hex shader needs the same hint. An include is what
## keeps one source of truth once there are two shaders rather than one.
## https://github.com/snackpackgames/cosmicparade/issues/163

const INCLUDE_PATH := "res://common/surface_sampler.gdshaderinc"
const SHARED_PATH := "res://common/surface.gdshader"


func test_the_filter_hint_lives_in_one_include_both_shaders_can_share() -> void:
	var include := FileAccess.get_file_as_string(INCLUDE_PATH)
	assert_string_contains(include, "filter_nearest_mipmap")
	var shared := FileAccess.get_file_as_string(SHARED_PATH)
	assert_string_contains(shared, '#include "%s"' % INCLUDE_PATH)
	assert_false(
		shared.contains("filter_nearest_mipmap"),
		"the hint must not be declared twice: the include is the one source of truth"
	)


func test_the_shared_shader_still_exposes_the_texture_it_samples() -> void:
	var shader: Shader = load(SHARED_PATH)
	var names: Array = RenderingServer.get_shader_parameter_list(shader.get_rid()).map(
		func(parameter: Dictionary) -> String: return parameter["name"]
	)
	assert_has(names, "albedo_texture")
