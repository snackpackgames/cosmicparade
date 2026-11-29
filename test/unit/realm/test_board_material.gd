extends GutTest
## The board's placeholder material. Art is deferred; this only has to render.

func test_it_uses_the_shared_surface_shader() -> void:
	var material := BoardMaterial.create()
	assert_eq(material.shader, load("res://common/surface.gdshader"))


func test_it_supplies_the_albedo_texture_the_shader_samples() -> void:
	assert_not_null(BoardMaterial.create().get_shader_parameter("albedo_texture"))


func test_the_ground_uses_the_hex_shader_that_grouts_its_edges() -> void:
	var material := BoardMaterial.create_ground()
	assert_eq(material.shader, load("res://realm/hex_surface.gdshader"))
	assert_not_null(material.get_shader_parameter("albedo_texture"))


func test_the_grout_sits_at_the_hex_edge_circumradius_puts_it_at() -> void:
	var material := BoardMaterial.create_ground()
	assert_almost_eq(
		material.get_shader_parameter("hex_inradius") as float,
		HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0,
		0.0001,
		"the band must follow CIRCUMRADIUS, not a copied number"
	)


func test_the_grout_is_narrower_than_the_hex_so_it_reads_as_a_band() -> void:
	var material := BoardMaterial.create_ground()
	assert_lt(
		material.get_shader_parameter("grout_width") as float,
		material.get_shader_parameter("hex_inradius") as float,
		"a band as wide as the inradius grouts the whole hex"
	)


func test_the_width_cannot_be_dialled_past_the_hex_in_the_inspector() -> void:
	var shader: Shader = BoardMaterial.create_ground().shader
	var widths: Array = RenderingServer.get_shader_parameter_list(shader.get_rid()).filter(
		func(parameter: Dictionary) -> bool: return parameter["name"] == "grout_width"
	)
	var ceiling: float = (widths[0]["hint_string"] as String).split(",")[1].to_float()
	assert_lt(ceiling, HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0)



## The riser's grout runs down the hex's vertical corner edges, and a corner is where the
## boundary reaches the circumradius rather than the inradius.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_the_riser_grout_finds_the_corners_circumradius_puts_it_at() -> void:
	assert_almost_eq(
		BoardMaterial.create_ground().get_shader_parameter("hex_circumradius") as float,
		HexCoordinates.CIRCUMRADIUS,
		0.0001,
		"the corner band must follow CIRCUMRADIUS, not a copied number"
	)


## The risers carry a wider band than the lids. A lid is seen nearly face-on from the realm's
## camera and projects at close to its full width; a riser is seen edge-on and its band
## compresses with the wall, so the same number reads as a hairline there.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_the_risers_carry_a_wider_band_than_the_lids() -> void:
	var material := BoardMaterial.create_ground()
	assert_gt(
		material.get_shader_parameter("riser_grout_width") as float,
		material.get_shader_parameter("grout_width") as float,
		"a riser band the width of a lid's reads as a hairline at the camera's angle"
	)
	assert_lt(
		material.get_shader_parameter("riser_grout_width") as float,
		material.get_shader_parameter("hex_inradius") as float,
		"a band as wide as the inradius grouts the whole wall"
	)
