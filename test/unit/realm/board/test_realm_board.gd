extends GutTest
## The realm board: a core and its wings, one hex space per coordinate it was given.

const REALM_SCENE := preload("res://realm/realm.tscn")
const BOARD_SCENE := preload("res://realm/board/realm_board.tscn")
const TRIANGLE := preload("res://data/realm/wing_shape/triangle.tres")
const DISC := preload("res://data/realm/wing_shape/disc.tres")
const CORE_HEXES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]
# CORE_HEXES with the one hex a Swell brings. Spelt out because adding two typed arrays
# yields an untyped one, which set_layout refuses.
const GROWN: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(5, 0)]
const FIRST_ANCHOR := Vector2i(5, -1)
const SECOND_ANCHOR := Vector2i(-5, 1)
# The triangle's six offsets laid at each anchor. Spelt out so the test names the hexes it
# expects rather than recomputing them from the same figure the board read.
const WING_HEXES: Array[Vector2i] = [
	Vector2i(5, -1), Vector2i(6, -1), Vector2i(7, -1), Vector2i(5, 0), Vector2i(6, 0),
	Vector2i(5, 1),
]
const SECOND_WING_HEXES: Array[Vector2i] = [
	Vector2i(-5, 1), Vector2i(-4, 1), Vector2i(-3, 1), Vector2i(-5, 2), Vector2i(-4, 2),
	Vector2i(-5, 3),
]
const LID_SHADER := preload("res://realm/board/lid_surface.gdshader")
const RISER_SHADER := preload("res://realm/board/riser_surface.gdshader")

# Both wings live for the whole test, because the board matches a wing to its node by object
# identity: handing out a fresh `PlacedWing` per call would be handing over a different wing.
var _wing_one: PlacedWing
var _wing_two: PlacedWing


func before_each() -> void:
	_wing_one = PlacedWing.new(TRIANGLE, 0, FIRST_ANCHOR)
	_wing_two = PlacedWing.new(TRIANGLE, 0, SECOND_ANCHOR)


func _first_wing() -> PlacedWing:
	return _wing_one


func _second_wing() -> PlacedWing:
	return _wing_two


func _board(zones: Array[InfluenceZone]) -> RealmBoard:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	board.zones = zones
	board.set_layout(CORE_HEXES, [] as Array[PlacedWing], null)
	return board


func _board_with_a_wing() -> RealmBoard:
	var board := _board([] as Array[InfluenceZone])
	board.set_layout(CORE_HEXES, [_first_wing()] as Array[PlacedWing], null)
	return board


func _board_with_two_wings() -> RealmBoard:
	var board := _board([] as Array[InfluenceZone])
	board.set_layout(
		CORE_HEXES, [_first_wing(), _second_wing()] as Array[PlacedWing], null
	)
	return board


## A realm with a wing standing on it, reached the way a player reaches one: two ring Swells to
## the concentric ceiling, then a wing sited at (-7, 1), west of the core and clear of the Mooring's
## pier. The board under test is the realm's own.
func _realm_with_a_sited_wing() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	realm.balance.grant(1000)
	realm.take_ring()
	realm.take_ring()
	realm.attach_wing(DISC)
	realm.carry.aim(Vector2i(-7, 1))
	realm.carry.place()
	await wait_frames(1)
	return realm


# The board instantiates `hex_space.tscn` rather than the bare script, so a hex authored in the
# editor is the hex the board builds. https://github.com/snackpackgames/cosmicparade/issues/148
func test_every_space_it_builds_is_an_instance_of_the_hex_scene() -> void:
	var board := _board([] as Array[InfluenceZone])
	for hex: Vector2i in CORE_HEXES:
		assert_eq(board.hex_space(hex).scene_file_path, "res://realm/board/hex_space.tscn")


func test_it_builds_one_hex_space_per_coordinate_it_was_given() -> void:
	var board := _board([] as Array[InfluenceZone])
	for hex: Vector2i in CORE_HEXES:
		assert_not_null(board.hex_space(hex), "no space built for %s" % hex)


func test_a_fresh_realm_is_flat() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/27
	var board := _board([] as Array[InfluenceZone])
	for hex: Vector2i in CORE_HEXES:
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
	assert_eq(board.space_count(), CORE_HEXES.size())


func test_set_layout_adds_the_spaces_a_swell_brings() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.set_layout(GROWN, [] as Array[PlacedWing], null)
	assert_not_null(board.hex_space(Vector2i(5, 0)))
	assert_eq(board.space_count(), 4)


func test_set_layout_frees_the_spaces_a_lifted_wing_takes_away() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.set_layout([Vector2i.ZERO] as Array[Vector2i], [] as Array[PlacedWing], null)
	await wait_frames(1)
	assert_null(board.hex_space(Vector2i(1, 0)))
	assert_eq(board.space_count(), 1)


func test_set_layout_leaves_an_unchanged_space_alone() -> void:
	var board := _board([] as Array[InfluenceZone])
	var space := board.hex_space(Vector2i.ZERO)
	board.set_layout(GROWN, [] as Array[PlacedWing], null)
	assert_eq(board.hex_space(Vector2i.ZERO), space, "the same node, not a rebuilt one")


func test_a_new_space_takes_the_depth_the_zones_already_give_it() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/59 — a Swell can raise
	# ground on the new land with nothing newly placed.
	var board := _board([
		InfluenceZone.new(Domain.Kind.FOREST, [Vector2i(5, 0)]),
		InfluenceZone.new(Domain.Kind.FOREST, [Vector2i(5, 0)]),
	] as Array[InfluenceZone])
	board.set_layout(GROWN, [] as Array[PlacedWing], null)
	assert_almost_eq(
		board.hex_space(Vector2i(5, 0)).top_height(), Elevation.height_for_depth(1), 0.0001
	)


## Goal 4, and the test that catches a frame applied twice or not at all. `RealmBoard` has no
## `hexes()` and does not need one: the test knows what it laid out.
func test_every_space_ends_where_the_board_says_it_goes() -> void:
	var board := _board_with_a_wing()
	for hex: Vector2i in CORE_HEXES + WING_HEXES:
		var centre := HexCoordinates.center_of(hex)
		var space := board.hex_space(hex)
		assert_almost_eq(space.global_position.x, centre.x, 0.0001, "hex %s x" % hex)
		assert_almost_eq(space.global_position.z, centre.z, 0.0001, "hex %s z" % hex)


func test_a_wings_spaces_are_parented_to_its_node() -> void:
	var board := _board_with_a_wing()
	for hex: Vector2i in WING_HEXES:
		assert_true(board.hex_space(hex).get_parent() is Wing, "hex %s is loose" % hex)
	for hex: Vector2i in CORE_HEXES:
		assert_false(board.hex_space(hex).get_parent() is Wing, "core hex %s is on a wing" % hex)


## `adr/0015`: the lookup knows nothing about groups.
func test_the_lookup_answers_the_same_way_for_a_core_hex_and_a_wing_hex() -> void:
	var board := _board_with_a_wing()
	assert_not_null(board.hex_space(CORE_HEXES[0]))
	assert_not_null(board.hex_space(WING_HEXES[0]))
	assert_null(board.hex_space(Vector2i(99, -99)))


## Review Focus 2: parking a mid-list wing must not disturb the ones after it.
func test_lifting_a_wing_leaves_the_others_alone() -> void:
	var board := _board_with_two_wings()
	var second: Wing = board.hex_space(SECOND_WING_HEXES[0]).get_parent()
	var spaces: Array[HexSpace] = []
	for hex: Vector2i in SECOND_WING_HEXES:
		spaces.append(board.hex_space(hex))
	board.set_layout(CORE_HEXES, [_second_wing()] as Array[PlacedWing], _first_wing())
	assert_eq(board.hex_space(SECOND_WING_HEXES[0]).get_parent(), second, "same node")
	for index in SECOND_WING_HEXES.size():
		assert_eq(board.hex_space(SECOND_WING_HEXES[index]), spaces[index], "same space")


## Review Focus 4: the preview switches off by asking for nothing, which no geometry can say.
func test_an_empty_layout_empties_the_board() -> void:
	var board := _board_with_a_wing()
	board.set_layout([] as Array[Vector2i], [] as Array[PlacedWing], null)
	assert_eq(board.space_count(), 0, "nothing is drawn")
	assert_null(board.hex_space(CORE_HEXES[0]))


func test_a_carried_wings_node_is_kept_but_holds_nothing() -> void:
	var board := _board_with_a_wing()
	var node: Wing = board.hex_space(WING_HEXES[0]).get_parent()
	board.set_layout(CORE_HEXES, [] as Array[PlacedWing], _first_wing())
	assert_eq(board.wing_node(_first_wing()), node, "the node waits for the wing to come back")
	assert_null(board.hex_space(WING_HEXES[0]), "but its hexes are off the board")


## `RealmGeometry.reattach` re-anchors the wing the board already knows, so the board is handed
## the same object at a new anchor. The node moves, and so does every space it still holds --
## a space left measured from the anchor the wing has left is the one thing goal 4 forbids.
func test_a_wing_handed_back_at_a_new_anchor_takes_its_spaces_with_it() -> void:
	var board := _board_with_a_wing()
	var node := board.wing_node(_first_wing())
	var kept := board.hex_space(Vector2i(6, -1))
	_first_wing().anchor = FIRST_ANCHOR + Vector2i(1, 0)
	board.set_layout(CORE_HEXES, [_first_wing()] as Array[PlacedWing], null)
	assert_eq(board.wing_node(_first_wing()), node, "the same node, moved")
	assert_eq(board.hex_space(Vector2i(6, -1)), kept, "a hex it kept keeps its space")
	for hex: Vector2i in _first_wing().hexes():
		var centre := HexCoordinates.center_of(hex)
		var space := board.hex_space(hex)
		assert_almost_eq(space.global_position.x, centre.x, 0.0001, "hex %s x" % hex)
		assert_almost_eq(space.global_position.z, centre.z, 0.0001, "hex %s z" % hex)


## A wing's node exists to hold wing behaviour, so it will hold things that are not hex spaces.
## Relocating it must re-frame its spaces and leave the rest alone.
func test_relocating_a_wing_tolerates_a_child_that_is_not_a_hex_space() -> void:
	var board := _board_with_a_wing()
	var extra := Node3D.new()
	extra.position = Vector3(1, 2, 3)
	board.wing_node(_first_wing()).add_child(extra)
	_first_wing().anchor = FIRST_ANCHOR + Vector2i(1, 0)
	board.set_layout(CORE_HEXES, [_first_wing()] as Array[PlacedWing], null)
	assert_eq(extra.get_parent(), board.wing_node(_first_wing()), "the extra child stays")
	assert_eq(extra.position, Vector3(1, 2, 3), "and is not re-measured")
	for hex: Vector2i in _first_wing().hexes():
		var centre := HexCoordinates.center_of(hex)
		var space := board.hex_space(hex)
		assert_almost_eq(space.global_position.x, centre.x, 0.0001, "hex %s x" % hex)
		assert_almost_eq(space.global_position.z, centre.z, 0.0001, "hex %s z" % hex)


## Nothing on the board moves a hex from the core onto a wing today, but the board draws whatever
## layout it is handed, and a space that changed group is still the same space in the same place.
func test_a_hex_that_changes_group_keeps_its_space_and_its_place() -> void:
	var board := _board([] as Array[InfluenceZone])
	var space := board.hex_space(Vector2i.ZERO)
	var swallowing := PlacedWing.new(TRIANGLE, 0, Vector2i.ZERO)
	board.set_layout([] as Array[Vector2i], [swallowing] as Array[PlacedWing], null)
	assert_eq(board.hex_space(Vector2i.ZERO), space, "the same space, re-homed")
	assert_true(space.get_parent() is Wing, "it should be on the wing that swallowed it")
	assert_almost_eq(space.global_position.x, 0.0, 0.0001)
	assert_almost_eq(space.global_position.z, 0.0, 0.0001)


## Goal 2: the tree reads rather than enumerates. `Core` is authored in the scene because it is
## structure and not generated state; a wing arrives with the wing.
func test_the_board_is_a_core_and_its_wings() -> void:
	var board := _board_with_a_wing()
	var names: Array[String] = []
	for child in board.get_children():
		names.append(child.name)
	assert_eq(names, ["Core", "Triangle"] as Array[String])


## The whole point of a wing being a transform rather than a label: a relocated wing is the same
## object, so it is the same node afterwards, standing at its new anchor with its spaces reporting
## their new board coordinates. Without this the design is the cheaper option wearing a transform.
## Driven through `Realm` because a relocation is a carry, and the carry is where the wing's own
## object survives the move.
## https://github.com/snackpackgames/cosmicparade/issues/178
func test_a_relocated_wing_is_the_same_node_at_its_new_anchor() -> void:
	var realm := await _realm_with_a_sited_wing()
	var placed: PlacedWing = realm.state.geometry.wings[0]
	var node := realm.board.wing_node(placed)
	assert_not_null(node, "the wing should be drawn as a node")
	realm.cursor.aim_at(Vector2i(-7, 1))
	realm.lift_wing_under_cursor()
	realm.carry.aim(Vector2i(-1, -6))
	assert_true(realm.carry.place(), "the move should be allowed")
	await wait_frames(1)
	assert_eq(realm.board.wing_node(placed), node, "the wing came back as the same node")
	assert_eq(realm.state.geometry.wings[0], placed, "and as the same wing")
	var centre := HexCoordinates.center_of(placed.anchor)
	assert_almost_eq(node.position.x, centre.x, 0.0001, "the node stands at the new anchor")
	assert_almost_eq(node.position.z, centre.z, 0.0001, "the node stands at the new anchor")
	for hex: Vector2i in placed.hexes():
		var space := realm.board.hex_space(hex)
		assert_not_null(space, "no space for %s" % hex)
		assert_eq(space.hex, hex, "a space reports its board coordinate, never a wing-local one")
		assert_almost_eq(
			space.global_position.x, HexCoordinates.center_of(hex).x, 0.0001, "hex %s x" % hex
		)
		assert_almost_eq(
			space.global_position.z, HexCoordinates.center_of(hex).z, 0.0001, "hex %s z" % hex
		)


func test_the_realm_scene_builds_a_radius_three_board() -> void:
	var realm: Node3D = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	assert_eq(realm.board.space_count(), 37 + 5, "the radius-3 core and the Mooring's pier")


## The realm instantiates `realm_board.tscn` rather than declaring a bare script node, for the
## same reason the board instantiates `hex_space.tscn`: a board authored in the editor is the
## board the realm runs. It also means `RealmBoard` can be opened, previewed and run on its own.
## https://github.com/snackpackgames/cosmicparade/issues/176
func test_the_realm_uses_the_board_scene_rather_than_a_bare_script_node() -> void:
	var realm: Node3D = add_child_autofree(REALM_SCENE.instantiate())
	var board: RealmBoard = realm.get_node("RealmBoard")
	assert_eq(
		board.scene_file_path,
		"res://realm/board/realm_board.tscn",
		"the realm declared its own board instead of instancing the scene"
	)


## Opening the board on its own must draw a board, which is the whole point of it being a scene.
func test_the_board_scene_stands_on_its_own() -> void:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	assert_eq(board.scene_file_path, "res://realm/board/realm_board.tscn")
	board.set_layout(CORE_HEXES, [] as Array[PlacedWing], null)
	for hex: Vector2i in CORE_HEXES:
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
	# rather than the child count, because `set_layout` frees with `queue_free` and the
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
	for hex: Vector2i in CORE_HEXES:
		_assert_grouted(board.hex_space(hex), "hex %s" % hex)


# Reaches the first space with no materials built yet, which is the path an editor preview
# takes: the board is handed a layout before anything else has asked it for a material.
func test_a_space_added_without_a_build_first_is_grouted_too() -> void:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	board.set_layout([Vector2i(3, -1)] as Array[Vector2i], [] as Array[PlacedWing], null)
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
	lone.set_layout([Vector2i.ZERO] as Array[Vector2i], [] as Array[PlacedWing], null)
	var crowded: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	var hexes: Array[Vector2i] = [Vector2i.ZERO]
	for direction: Vector2i in HexCoordinates.DIRECTIONS:
		hexes.append(direction)
	crowded.set_layout(hexes, [] as Array[PlacedWing], null)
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


func test_a_fresh_board_marks_nothing() -> void:
	var board := _board([] as Array[InfluenceZone])
	assert_eq(board.refused_hexes(), [] as Array[Vector2i])


func test_marking_shows_exactly_the_hexes_it_was_given() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.mark_refused([Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])
	var marked := board.refused_hexes()
	marked.sort()
	assert_eq(marked, [Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])


func test_marking_again_replaces_the_previous_marks() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.mark_refused([Vector2i.ZERO] as Array[Vector2i])
	board.mark_refused([Vector2i(1, 0)] as Array[Vector2i])
	assert_eq(board.refused_hexes(), [Vector2i(1, 0)] as Array[Vector2i])


func test_marking_nothing_removes_every_mark() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.mark_refused([Vector2i.ZERO] as Array[Vector2i])
	board.mark_refused([] as Array[Vector2i])
	assert_eq(board.refused_hexes(), [] as Array[Vector2i])


func test_a_mark_is_not_solid_so_it_never_shadows_the_cursor_ray() -> void:
	var board := _board([] as Array[InfluenceZone])
	var mark := board.hex_space(Vector2i.ZERO).get_node("RefusalMark")
	assert_true(mark is MeshInstance3D)
	assert_eq(mark.find_children("*", "CollisionShape3D", true, false).size(), 0)


func test_refusing_an_off_board_hex_marks_nothing_and_does_not_fail() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.mark_refused([Vector2i(0, 0), Vector2i(9, 9)] as Array[Vector2i])
	assert_eq(board.refused_hexes(), [Vector2i(0, 0)] as Array[Vector2i])

