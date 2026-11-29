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


## The baked cobble, from #165. `create_ground` used to generate its own two-tone checker;
## now it loads the four maps `scripts/bake-materials.sh` writes, and the shader composes
## them. https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_ground_samples_every_map_the_bake_produces() -> void:
	var material := BoardMaterial.create_ground()
	for parameter: String in [
		"albedo_texture", "normal_texture", "orm_texture", "emission_texture"
	]:
		assert_not_null(material.get_shader_parameter(parameter), parameter)


func test_the_ground_no_longer_generates_its_own_texture() -> void:
	var albedo: Texture2D = BoardMaterial.create_ground().get_shader_parameter("albedo_texture")
	assert_eq(albedo.get_width(), 256, "the baked cobble, not the 8px checker")


## One tile of the texture has to span the same distance in the shader as it does in the mesh,
## and the mesh is what applies `HexSpace.UV_SCALE` to its world positions. A second copy of
## that number in `BoardMaterial` is a second copy that can drift.
func test_the_shader_is_told_the_uv_scale_the_mesh_used() -> void:
	assert_almost_eq(
		BoardMaterial.create_ground().get_shader_parameter("uv_scale") as float,
		HexSpace.UV_SCALE,
		0.0001,
		"the mesh and the shader cannot be allowed to disagree"
	)


## `HexSpace._ready` and `RealmBoard._refresh_preview` build spaces under `@tool`, and
## `create_ground` now loads imported PNGs where it used to generate an Image in memory. A
## missing `.import` would leave the preview -- and this -- with a null texture.
func test_a_space_the_editor_preview_builds_gets_the_same_material() -> void:
	var space: HexSpace = add_child_autofree(preload("res://realm/hex_space.tscn").instantiate())
	space.configure(Vector2i.ZERO, BoardMaterial.create_ground())
	space.set_depth(0)
	var material: ShaderMaterial = space.get_node("MeshInstance3D").material_override
	var albedo: Texture2D = material.get_shader_parameter("albedo_texture")
	assert_not_null(albedo, "the previewed space has no texture at all")
	assert_eq(albedo.get_width(), 256, "the preview got something other than the baked cobble")


## How hard the baked normal map bends the surface. A shader default would be neither
## single-sourced nor readable back headless, which is why every other number here is a
## constant too. https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_normal_map_strength_is_a_constant_and_not_a_shader_default() -> void:
	assert_almost_eq(
		BoardMaterial.create_ground().get_shader_parameter("relief") as float,
		BoardMaterial.RELIEF,
		0.0001
	)


## The divine power in the gaps, from #165. The emission web is the light holding the pile
## together; a hex boundary is where it burns hardest.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_seam_is_the_web_burning_harder_and_not_a_second_light() -> void:
	var material := BoardMaterial.create_ground()
	assert_gt(
		material.get_shader_parameter("seam_energy") as float,
		1.0,
		"a hex boundary is where the pile is held together hardest"
	)
	assert_lt(
		material.get_shader_parameter("seam_floor") as float,
		0.1,
		"a solid bar along the rim reads as neon piping"
	)


func test_the_stone_under_a_seam_darkens_so_the_light_is_what_is_seen() -> void:
	assert_lt(BoardMaterial.create_ground().get_shader_parameter("seam_darkening") as float, 1.0)


func test_nothing_tints_the_seam_into_the_albedo_any_more() -> void:
	var source := FileAccess.get_file_as_string("res://realm/hex_surface.gdshader")
	assert_false(source.contains("grout_color"), "replaced by seam_color, which is emissive")
	assert_null(BoardMaterial.create_ground().get_shader_parameter("grout_color"))


## How deep the board's rim break eats into a lid.
##
## Not an invented number: `FurnitureView.PRISM_INSET` leaves exactly this much of every lid
## with no furniture geometry on it, and the break is bounded by that margin. The board does
## not reference FurnitureView to get it (`adr/0018`), so this pins the relationship instead
## -- if the inset moves, this fails rather than the rim quietly starting to eat placeable
## ground. https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_rim_break_never_eats_ground_a_piece_can_stand_on() -> void:
	var inradius := HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0
	assert_almost_eq(
		BoardMaterial.RIM_BREAK_WIDTH, (1.0 - FurnitureView.PRISM_INSET) * inradius, 0.0001
	)
	assert_gt(
		BoardMaterial.RIM_BREAK_WIDTH,
		BoardMaterial.GROUT_WIDTH * 4.0,
		"clamped to the grout band, no whole stone fits and the break is a hairline"
	)
