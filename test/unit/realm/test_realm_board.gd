extends GutTest
## The realm board: one hex space per coordinate it was given.

const REALM_SCENE := preload("res://realm/realm.tscn")
const BOARD_SCENE := preload("res://realm/realm_board.tscn")
const HEXES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]
# HEXES with the one hex a Swell brings. Spelt out because adding two typed arrays
# yields an untyped one, which set_hexes refuses.
const GROWN: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(5, 0)]
const LID_SHADER := preload("res://realm/lid_surface.gdshader")
const RISER_SHADER := preload("res://realm/riser_surface.gdshader")


func _board(zones: Array[InfluenceZone]) -> RealmBoard:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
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


## The realm instantiates `realm_board.tscn` rather than declaring a bare script node, for the
## same reason the board instantiates `hex_space.tscn`: a board authored in the editor is the
## board the realm runs. It also means `RealmBoard` can be opened, previewed and run on its own.
## https://github.com/snackpackgames/cosmicparade/issues/176
func test_the_realm_uses_the_board_scene_rather_than_a_bare_script_node() -> void:
	var realm: Node3D = add_child_autofree(REALM_SCENE.instantiate())
	var board: RealmBoard = realm.get_node("RealmBoard")
	assert_eq(
		board.scene_file_path,
		"res://realm/realm_board.tscn",
		"the realm declared its own board instead of instancing the scene"
	)


## Opening the board on its own must draw a board, which is the whole point of it being a scene.
func test_the_board_scene_stands_on_its_own() -> void:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	assert_eq(board.scene_file_path, "res://realm/realm_board.tscn")
	board.build(HEXES)
	for hex: Vector2i in HEXES:
		assert_not_null(board.hex_space(hex), "no space built for %s" % hex)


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
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	assert_eq(board.preview_radius, RealmGeometry.CORE_START_RADIUS)
	assert_true(board.preview_in_editor, "off by default would leave the viewport empty")


func test_the_preview_draws_the_core_at_the_radius_it_was_given() -> void:
	# The counts are `adr/0015`'s: radius 3 opens at 37 hexes and concentric growth
	# caps at radius 5, which is 91 -- the README's original "10x10" on a hex lattice.
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	assert_eq(board._preview_hexes().size(), 37, "the opening board")
	board.preview_radius = RealmGeometry.CORE_MAX_RADIUS
	assert_eq(board._preview_hexes().size(), 91, "the concentric ceiling")
	board.preview_in_editor = false
	assert_eq(board._preview_hexes().size(), 0, "switched off, it draws nothing")


## The board's own shaders, not the shared one: they are what draw the band along every hex
## edge, without which two neighbours at the same height read as one surface. One per face,
## because a weathered lid and a cut riser have different jobs.
## https://github.com/snackpackgames/cosmicparade/issues/163
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_every_space_it_builds_wears_the_grouted_ground_materials() -> void:
	var board := _board([] as Array[InfluenceZone])
	for hex: Vector2i in HEXES:
		_assert_grouted(board.hex_space(hex), "hex %s" % hex)


# Reaches `_add_space` with no materials built yet, which is the path an editor preview takes:
# `set_hexes` without a `build` before it.
func test_a_space_added_without_a_build_first_is_grouted_too() -> void:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	board.set_hexes([Vector2i(3, -1)] as Array[Vector2i])
	_assert_grouted(board.hex_space(Vector2i(3, -1)), "a space added without a build")


## Each face is its own node with its own `material_override` now, where it used to be two
## surface overrides on one mesh. https://github.com/snackpackgames/cosmicparade/issues/165
func _assert_grouted(space: HexSpace, what: String) -> void:
	assert_eq(
		_material_of(space, "Lid").shader, LID_SHADER, "%s has no lid material" % what
	)
	assert_eq(
		_material_of(space, "Riser").shader, RISER_SHADER, "%s has no riser material" % what
	)


func _material_of(space: HexSpace, face: String) -> ShaderMaterial:
	return (space.get_node(face) as MeshInstance3D).material_override as ShaderMaterial


## Nothing about a hex varies with what is beside it any more: #165's rim break is gone, and
## with it the only thing that ever asked. A wing joined to the core by a single edge used to
## be the hard case; now it is the same case as any other.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_a_lone_hex_is_built_no_differently_from_one_with_six_neighbours() -> void:
	var lone: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	lone.build([Vector2i.ZERO] as Array[Vector2i])
	var crowded: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	var hexes: Array[Vector2i] = [Vector2i.ZERO]
	for direction: Vector2i in HexCoordinates.DIRECTIONS:
		hexes.append(direction)
	crowded.build(hexes)
	for face: String in ["Lid", "Riser"]:
		# The same resource, not merely equal arrays: every hex on the board shares one mesh
		# per face now, so "built no differently" is true by construction and this is what
		# would catch anything starting to make per-hex copies again.
		assert_eq(
			_mesh_of(lone, Vector2i.ZERO, face),
			_mesh_of(crowded, Vector2i.ZERO, face),
			"%s differs between a lone hex and a surrounded one" % face
		)
	assert_eq(
		lone.hex_space(Vector2i.ZERO).top_height(),
		crowded.hex_space(Vector2i.ZERO).top_height(),
		"same height"
	)


func _mesh_of(board: RealmBoard, hex: Vector2i, face: String) -> Mesh:
	return (board.hex_space(hex).get_node(face) as MeshInstance3D).mesh
