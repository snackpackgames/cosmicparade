extends GutTest
## The realm board: one hex space per coordinate it was given.

const REALM_SCENE := preload("res://realm/realm.tscn")
const HEXES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]
# HEXES with the one hex a Swell brings. Spelt out because adding two typed arrays
# yields an untyped one, which set_hexes refuses.
const GROWN: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(5, 0)]
const GROUND_SHADER := preload("res://realm/hex_surface.gdshader")


func _board(zones: Array[InfluenceZone]) -> RealmBoard:
	var board: RealmBoard = add_child_autofree(RealmBoard.new())
	board.zones = zones
	board.build(HEXES)
	return board


# The board instantiates `hex_space.tscn` rather than the bare script, so a hex authored in the
# editor is the hex the board builds. https://github.com/snackpackgames/cosmicparade/issues/148
func test_every_space_it_builds_is_an_instance_of_the_hex_scene() -> void:
	var board := _board([] as Array[InfluenceZone])
	for hex: Vector2i in HEXES:
		assert_eq(board.hex_space(hex).scene_file_path, "res://realm/hex_space.tscn")


func test_it_builds_one_hex_space_per_coordinate_it_was_given() -> void:
	var board := _board([] as Array[InfluenceZone])
	for hex: Vector2i in HEXES:
		assert_not_null(board.hex_space(hex), "no space built for %s" % hex)


func test_a_fresh_realm_is_flat() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/27
	var board := _board([] as Array[InfluenceZone])
	for hex: Vector2i in HEXES:
		assert_almost_eq(board.hex_space(hex).top_height(), 0.0, 0.0001)


func test_it_raises_a_hex_two_same_domain_zones_cover() -> void:
	var zones: Array[InfluenceZone] = [
		InfluenceZone.new(Domain.Kind.STONE, [Vector2i.ZERO, Vector2i(1, 0)]),
		InfluenceZone.new(Domain.Kind.STONE, [Vector2i.ZERO]),
	]
	var board := _board(zones)
	assert_almost_eq(
		board.hex_space(Vector2i.ZERO).top_height(), Elevation.height_for_depth(1), 0.0001
	)
	assert_almost_eq(board.hex_space(Vector2i(1, 0)).top_height(), 0.0, 0.0001)


func test_removing_a_zone_lowers_the_ground_it_raised() -> void:
	# Height always equals current depth; there is no high-water mark.
	# https://github.com/snackpackgames/cosmicparade/issues/38
	var zones: Array[InfluenceZone] = [
		InfluenceZone.new(Domain.Kind.FOREST, [Vector2i.ZERO]),
		InfluenceZone.new(Domain.Kind.FOREST, [Vector2i.ZERO]),
	]
	var board := _board(zones)
	assert_gt(board.hex_space(Vector2i.ZERO).top_height(), 0.0)
	board.zones = [zones[0]] as Array[InfluenceZone]
	board.rebuild([Vector2i.ZERO] as Array[Vector2i])
	assert_almost_eq(board.hex_space(Vector2i.ZERO).top_height(), 0.0, 0.0001)


func test_rebuild_touches_only_the_hexes_it_was_given() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.zones = [
		InfluenceZone.new(Domain.Kind.GALE, [Vector2i.ZERO, Vector2i(1, 0)]),
		InfluenceZone.new(Domain.Kind.GALE, [Vector2i.ZERO, Vector2i(1, 0)]),
	] as Array[InfluenceZone]
	board.rebuild([Vector2i.ZERO] as Array[Vector2i])
	assert_gt(board.hex_space(Vector2i.ZERO).top_height(), 0.0, "the named hex rebuilt")
	assert_almost_eq(
		board.hex_space(Vector2i(1, 0)).top_height(), 0.0, 0.0001,
		"an unnamed hex must be left alone even when its coverage changed"
	)


# Review Focus 3: zone edges and Swell will name hexes off the board.
func test_rebuilding_a_hex_the_board_does_not_hold_is_a_no_op() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.rebuild([Vector2i(99, -99)] as Array[Vector2i])
	assert_null(board.hex_space(Vector2i(99, -99)))
	assert_eq(board.get_child_count(), HEXES.size())


func test_set_hexes_adds_the_spaces_a_swell_brings() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.set_hexes(GROWN)
	assert_not_null(board.hex_space(Vector2i(5, 0)))
	assert_eq(board.get_child_count(), 4)


func test_set_hexes_frees_the_spaces_a_lifted_wing_takes_away() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.set_hexes([Vector2i.ZERO] as Array[Vector2i])
	await wait_frames(1)
	assert_null(board.hex_space(Vector2i(1, 0)))
	assert_eq(board.get_child_count(), 1)


func test_set_hexes_leaves_an_unchanged_space_alone() -> void:
	var board := _board([] as Array[InfluenceZone])
	var space := board.hex_space(Vector2i.ZERO)
	board.set_hexes(GROWN)
	assert_eq(board.hex_space(Vector2i.ZERO), space, "the same node, not a rebuilt one")


func test_a_new_space_takes_the_depth_the_zones_already_give_it() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/59 — a Swell can raise
	# ground on the new land with nothing newly placed.
	var board := _board([
		InfluenceZone.new(Domain.Kind.FOREST, [Vector2i(5, 0)]),
		InfluenceZone.new(Domain.Kind.FOREST, [Vector2i(5, 0)]),
	] as Array[InfluenceZone])
	board.set_hexes(GROWN)
	assert_almost_eq(
		board.hex_space(Vector2i(5, 0)).top_height(), Elevation.height_for_depth(1), 0.0001
	)


func test_the_realm_scene_builds_a_radius_three_board() -> void:
	var realm: Node3D = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	assert_eq(realm.get_node("RealmBoard").get_child_count(), 37)


func test_the_realm_scene_instantiates_with_a_board() -> void:
	var realm: Node3D = add_child_autofree(REALM_SCENE.instantiate())
	assert_not_null(realm.get_node_or_null("RealmBoard"), "the scene should hold a RealmBoard")


func test_the_realm_scene_is_not_the_main_scene() -> void:
	assert_eq(
		ProjectSettings.get_setting("application/run/main_scene"), "res://ui/title/title.tscn"
	)


func test_the_editor_preview_never_runs_outside_the_editor() -> void:
	# The preview exists only so the scene is not empty in the editor viewport
	# (https://github.com/snackpackgames/cosmicparade/issues/146). Drop the
	# `Engine.is_editor_hint()` guard and touching either property mid-game would rebuild
	# the live board from a radius nobody is playing. Asserted through `hex_space`
	# rather than the child count, because `set_hexes` frees with `queue_free` and the
	# nodes would still be there this frame.
	var board := _board([] as Array[InfluenceZone])
	board.preview_radius = RealmGeometry.CORE_MAX_RADIUS
	assert_null(board.hex_space(Vector2i(4, 0)), "no hex arrives from a previewed radius")
	board.preview_in_editor = false
	assert_not_null(board.hex_space(Vector2i.ZERO), "and none is taken away")


func test_the_preview_opens_on_the_radius_the_realm_starts_at() -> void:
	var board: RealmBoard = add_child_autofree(RealmBoard.new())
	assert_eq(board.preview_radius, RealmGeometry.CORE_START_RADIUS)
	assert_true(board.preview_in_editor, "off by default would leave the viewport empty")


func test_the_preview_draws_the_core_at_the_radius_it_was_given() -> void:
	# The counts are `adr/0015`'s: radius 3 opens at 37 hexes and concentric growth
	# caps at radius 5, which is 91 -- the README's original "10x10" on a hex lattice.
	var board: RealmBoard = add_child_autofree(RealmBoard.new())
	assert_eq(board._preview_hexes().size(), 37, "the opening board")
	board.preview_radius = RealmGeometry.CORE_MAX_RADIUS
	assert_eq(board._preview_hexes().size(), 91, "the concentric ceiling")
	board.preview_in_editor = false
	assert_eq(board._preview_hexes().size(), 0, "switched off, it draws nothing")


## The ground's own shader, not the shared one: it is what draws grout along every hex edge,
## without which two neighbours at the same height read as one surface.
## https://github.com/snackpackgames/cosmicparade/issues/163
func test_every_space_it_builds_wears_the_grouted_ground_material() -> void:
	var board := _board([] as Array[InfluenceZone])
	for hex: Vector2i in HEXES:
		var instance: MeshInstance3D = board.hex_space(hex).get_node("MeshInstance3D")
		assert_eq(
			(instance.material_override as ShaderMaterial).shader,
			GROUND_SHADER,
			"hex %s is not grouted" % hex
		)


# Reaches `_add_space` with no material built yet, which is the path an editor preview takes:
# `set_hexes` without a `build` before it.
func test_a_space_added_without_a_build_first_is_grouted_too() -> void:
	var board: RealmBoard = add_child_autofree(RealmBoard.new())
	board.set_hexes([Vector2i(3, -1)] as Array[Vector2i])
	var instance: MeshInstance3D = board.hex_space(Vector2i(3, -1)).get_node("MeshInstance3D")
	assert_eq((instance.material_override as ShaderMaterial).shader, GROUND_SHADER)


## Which edges of a hex face nothing is the board's question, not the hex's: only the board
## knows what it built. https://github.com/snackpackgames/cosmicparade/issues/165
func _exposure_of(board: RealmBoard, hex: Vector2i) -> PackedVector2Array:
	return (
		board.hex_space(hex).get_node("MeshInstance3D").mesh.surface_get_arrays(0)[
			Mesh.ARRAY_TEX_UV2
		]
	)


func _pair() -> RealmBoard:
	var board: RealmBoard = add_child_autofree(RealmBoard.new())
	board.build([Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])
	return board


func test_a_hex_on_the_rim_is_exposed_on_the_edges_that_face_nothing() -> void:
	# `corner_offsets()` runs anticlockwise from 0 degrees and `DIRECTIONS` runs the other
	# way, so edge `i`'s neighbour is `DIRECTIONS[(6 - i) % 6]`. (1, 0) is `DIRECTIONS[0]`,
	# which is edge 0 -- the one edge of the origin hex that must NOT break.
	var uv2 := _exposure_of(_pair(), Vector2i.ZERO)
	assert_almost_eq(uv2[1].y, 0.0, 0.0001, "edge 0 faces its neighbour")
	assert_almost_eq(uv2[2].y, 0.0, 0.0001)
	assert_almost_eq(uv2[10].y, 1.0, 0.0001, "edge 1 faces nothing")


func test_the_hex_that_arrives_stops_its_neighbour_breaking_on_that_edge() -> void:
	# A space built before its neighbour saw an incomplete board, so exposure that is only
	# ever computed when a space is added is exposure that is wrong on every hex but the last.
	var board: RealmBoard = add_child_autofree(RealmBoard.new())
	board.build([Vector2i.ZERO] as Array[Vector2i])
	assert_almost_eq(_exposure_of(board, Vector2i.ZERO)[1].y, 1.0, 0.0001, "alone, so exposed")
	board.set_hexes([Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])
	assert_almost_eq(_exposure_of(board, Vector2i.ZERO)[1].y, 0.0, 0.0001, "no longer alone")


func test_shrinking_the_board_exposes_a_hex_that_used_to_be_interior() -> void:
	var board := _pair()
	board.set_hexes([Vector2i.ZERO] as Array[Vector2i])
	var uv2 := _exposure_of(board, Vector2i.ZERO)
	assert_almost_eq(uv2[1].y, 1.0, 0.0001, "its neighbour left; edge 0 now faces nothing")


## The one case that tells the right edge mapping from the wrong one.
##
## Edge `i` faces `DIRECTIONS[(6 - i) % 6]`, and every other exposure test here uses a
## neighbour at `(1, 0)` -- which is `DIRECTIONS[0]`, and 0 is a fixed point of that mapping.
## So those tests hold just as well under the wrong `DIRECTIONS[i]`, and the comment they
## carry asserts a relationship they do not check. A neighbour at `(1, -1)` is
## `DIRECTIONS[1]`, which the right mapping reads as edge 5 and the wrong one as edge 1.
func test_a_neighbour_off_the_mapping_s_fixed_points_pins_which_edge_faces_it() -> void:
	var board: RealmBoard = add_child_autofree(RealmBoard.new())
	board.build([Vector2i.ZERO, Vector2i(1, -1)] as Array[Vector2i])
	var uv2 := _exposure_of(board, Vector2i.ZERO)
	assert_almost_eq(uv2[46].y, 0.0, 0.0001, "edge 5 faces (1, -1), so it must not break")
	assert_almost_eq(uv2[47].y, 0.0, 0.0001)
	assert_almost_eq(uv2[10].y, 1.0, 0.0001, "and edge 1 faces nothing, so it must")
