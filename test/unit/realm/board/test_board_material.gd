extends GutTest
## The realm's materials: the board's two -- a weathered lid and a cut riser -- and the plain
## surface everything else wears, whose art is still deferred.

func test_it_uses_the_shared_surface_shader() -> void:
	var material := BoardMaterial.create()
	assert_eq(material.shader, load("res://common/surface.gdshader"))


func test_it_supplies_the_albedo_texture_the_shader_samples() -> void:
	assert_not_null(BoardMaterial.create().get_shader_parameter("albedo_texture"))


## The board is two materials now: a lid is the rock weathered and a riser is the same rock
## cut open, so each face carries only the job it has.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_each_face_of_the_board_wears_its_own_shader() -> void:
	assert_eq(BoardMaterial.create_lid().shader, load("res://realm/board/lid_surface.gdshader"))
	assert_eq(BoardMaterial.create_riser().shader, load("res://realm/board/riser_surface.gdshader"))


func test_the_lid_wears_the_ground_bake_and_the_riser_the_cobble() -> void:
	var lid: Texture2D = BoardMaterial.create_lid().get_shader_parameter("albedo_texture")
	var riser: Texture2D = BoardMaterial.create_riser().get_shader_parameter("albedo_texture")
	assert_eq(lid.get_width(), 512, "the ground bake")
	assert_eq(riser.get_width(), 256, "the cobble bake")


func test_both_faces_light_themselves_from_a_normal_and_an_orm_map() -> void:
	for material: ShaderMaterial in [BoardMaterial.create_lid(), BoardMaterial.create_riser()]:
		for parameter: String in ["albedo_texture", "normal_texture", "orm_texture"]:
			assert_not_null(material.get_shader_parameter(parameter), parameter)


## The web of light in the gaps burns on a cut face. A lid has no web behind its boundary,
## so it has no emission map to sample and no sampler for one.
func test_only_the_riser_carries_the_web() -> void:
	assert_not_null(BoardMaterial.create_riser().get_shader_parameter("emission_texture"))
	assert_null(BoardMaterial.create_lid().get_shader_parameter("emission_texture"))


## The band has to land on the lid's own rim, and a bevelled lid is inset from the hex's
## silhouette by however deep the chamfer was authored. Banding against the hex's full inradius
## would put the seam outside the lid entirely, where it would never draw -- which is exactly
## what happened the first time the rim was bevelled.
func test_the_grout_sits_at_the_lids_own_rim_wherever_the_bevel_put_it() -> void:
	var lid := load("res://assets/realm/hex_lid.res") as ArrayMesh
	var reach := lid.get_aabb().size.x * 0.5 * sqrt(3.0) / 2.0
	assert_almost_eq(
		BoardMaterial.create_lid().get_shader_parameter("hex_inradius") as float,
		reach,
		0.0001,
		"the band must be measured off the baked lid, not copied from a constant"
	)
	assert_lt(
		BoardMaterial.create_lid().get_shader_parameter("hex_inradius") as float,
		BoardMaterial.INRADIUS + 0.0001,
		"the lid can be inset from the hex but never wider than it"
	)


func test_the_grout_is_narrower_than_the_hex_so_it_reads_as_a_band() -> void:
	var material := BoardMaterial.create_lid()
	assert_lt(
		material.get_shader_parameter("grout_width") as float,
		material.get_shader_parameter("hex_inradius") as float,
		"a band as wide as the inradius grouts the whole hex"
	)


func test_the_width_cannot_be_dialled_past_the_hex_in_the_inspector() -> void:
	var shader: Shader = BoardMaterial.create_lid().shader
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
		BoardMaterial.create_riser().get_shader_parameter("hex_circumradius") as float,
		HexCoordinates.CIRCUMRADIUS,
		0.0001,
		"the corner band must follow CIRCUMRADIUS, not a copied number"
	)


## The risers carry a wider band than the lids. A lid is seen nearly face-on from the realm's
## camera and projects at close to its full width; a riser is seen edge-on and its band
## compresses with the wall, so the same number reads as a hairline there. One uniform now,
## two values: each face has only one band to carry.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_the_risers_carry_a_wider_band_than_the_lids() -> void:
	assert_gt(
		BoardMaterial.create_riser().get_shader_parameter("grout_width") as float,
		BoardMaterial.create_lid().get_shader_parameter("grout_width") as float,
		"a riser band the width of a lid's reads as a hairline at the camera's angle"
	)


## One tile of the lid spans four world units where a riser's spans two, so the chunk layout
## does not stamp once per hex. The geometry is authored now and carries no UVs, so these
## constants are the only copy of the board's texture density and the lid's is derived from the
## riser's rather than written out.
func test_the_lid_tiles_over_twice_the_distance_a_riser_does() -> void:
	assert_almost_eq(
		BoardMaterial.create_lid().get_shader_parameter("uv_scale") as float,
		BoardMaterial.RISER_UV_SCALE * 0.5,
		0.0001
	)
	assert_almost_eq(
		BoardMaterial.create_riser().get_shader_parameter("uv_scale") as float,
		BoardMaterial.RISER_UV_SCALE,
		0.0001
	)


## `HexSpace._ready` and `RealmBoard._refresh_preview` build spaces under `@tool`, and both
## materials load imported PNGs where the board once generated an Image in memory. A missing
## `.import` would leave the preview -- and this -- with a null texture.
func test_a_space_the_editor_preview_builds_gets_the_same_materials() -> void:
	var space: HexSpace = add_child_autofree(preload("res://realm/board/hex_space.tscn").instantiate())
	space.configure(Vector2i.ZERO, BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i.ZERO)
	space.set_depth(0)
	for face: String in ["Lid", "Riser"]:
		var instance: MeshInstance3D = space.get_node(face)
		var material: ShaderMaterial = instance.material_override as ShaderMaterial
		assert_not_null(material, "%s is undressed" % face)
		assert_not_null(
			material.get_shader_parameter("albedo_texture"), "%s got no texture at all" % face
		)


## How hard the baked normal map bends the surface. A shader default would be neither
## single-sourced nor readable back headless, which is why every other number here is a
## constant too. https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_normal_map_strength_is_a_constant_and_not_a_shader_default() -> void:
	for material: ShaderMaterial in [BoardMaterial.create_lid(), BoardMaterial.create_riser()]:
		assert_almost_eq(
			material.get_shader_parameter("relief") as float, BoardMaterial.RELIEF, 0.0001
		)


## The divine power in the gaps, from #165. On a riser the emission web is the light holding
## the pile together and a hex boundary is where it burns hardest, so the boundary's own floor
## is small: it is added on top of something already bright.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_riser_floor_stays_small_because_it_is_added_to_a_bright_web() -> void:
	var riser := BoardMaterial.create_riser()
	assert_gt(
		riser.get_shader_parameter("seam_energy") as float,
		1.0,
		"a hex boundary is where the pile is held together hardest"
	)
	assert_lt(riser.get_shader_parameter("seam_floor") as float, 0.1)


## A lid has no web behind its boundary, so its floor is the whole of its light and is far
## larger than the riser's. What keeps that from reading as neon piping -- #165's own
## anti-goal -- is not a small number but the rock breaking it: a boundary crossing an
## outcropping is occluded by it, so the light comes up between the chunks and the hex line is
## broken rather than a solid bar.
func test_the_lid_seam_is_broken_by_the_rock_rather_than_kept_dim() -> void:
	var lid := BoardMaterial.create_lid()
	assert_gt(lid.get_shader_parameter("seam_floor") as float, 0.2, "it is the only light")
	var occlusion: float = lid.get_shader_parameter("seam_rock_occlusion")
	assert_gt(occlusion, 0.5, "a boundary crossing rock has to break, or it is a solid bar")
	assert_lt(occlusion, 1.0, "and not vanish, or the hex read goes with it")


func test_the_stone_under_a_seam_darkens_so_the_light_is_what_is_seen() -> void:
	for material: ShaderMaterial in [BoardMaterial.create_lid(), BoardMaterial.create_riser()]:
		assert_lt(material.get_shader_parameter("seam_darkening") as float, 1.0)


func test_nothing_tints_the_seam_into_the_albedo_any_more() -> void:
	for path: String in [
		"res://realm/board/lid_surface.gdshader",
		"res://realm/board/riser_surface.gdshader",
	]:
		assert_false(
			FileAccess.get_file_as_string(path).contains("grout_color"),
			"%s: replaced by seam_color, which is emissive" % path
		)
	assert_null(BoardMaterial.create_lid().get_shader_parameter("grout_color"))


## The Mooring pier's deck wears its own plank bake on its own shader.
## https://github.com/snackpackgames/cosmicparade/issues/285
func test_the_pier_deck_wears_the_plank_bake_on_its_own_shader() -> void:
	var deck := BoardMaterial.create_pier_deck()
	assert_eq(deck.shader, load("res://realm/board/pier_deck.gdshader"))
	for map: String in ["albedo", "normal", "orm"]:
		var texture: Texture2D = deck.get_shader_parameter("%s_texture" % map)
		assert_not_null(texture, map)
		if texture != null:
			assert_string_ends_with(texture.resource_path, "planks_%s.png" % map)


func test_the_pier_deck_tiles_like_a_lid() -> void:
	var deck := BoardMaterial.create_pier_deck()
	assert_eq(deck.get_shader_parameter("uv_scale"), BoardMaterial.LID_UV_SCALE)
	assert_eq(deck.get_shader_parameter("hex_inradius"), BoardMaterial.lid_inradius())


# Instance uniforms are not in `get_shader_uniform_list`, so the source is read instead: the turn
# is the deck's own, and the influence uniforms come with the glaze include every board face uses.
func test_the_pier_deck_turns_and_reads_influence_per_instance() -> void:
	var code := BoardMaterial.create_pier_deck().shader.code
	assert_string_contains(code, "instance uniform float deck_turn")
	assert_string_contains(code, '#include "res://realm/board/influence_glaze.gdshaderinc"')


func test_the_pier_edge_is_the_planks_laid_triplanar() -> void:
	var edge := BoardMaterial.create_pier_edge()
	assert_string_ends_with(edge.albedo_texture.resource_path, "planks_albedo.png")
	assert_true(edge.uv1_triplanar)


# Projected in world space at the deck's own scale, so a 0.15-thick edge and a post show boards the
# size the deck does, not one tile crushed into a squashed wall; mipmapped, as the lid's maps are.
func test_the_pier_edge_tiles_in_world_space_at_the_decks_scale() -> void:
	var edge := BoardMaterial.create_pier_edge()
	assert_true(edge.uv1_world_triplanar, "world space, so the riser's scale cannot squash it")
	assert_eq(edge.uv1_scale, Vector3.ONE * BoardMaterial.LID_UV_SCALE)
	assert_eq(edge.texture_filter, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS)
