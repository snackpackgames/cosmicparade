extends GutTest
## The board draws the Mooring's pier under its own node, framed at the pier's root, and keeps that
## node while the pier is in hand.

const BOARD_SCENE := preload("res://realm/board/realm_board.tscn")
const PIER := preload("res://data/realm/wing_shape/mooring_pier.tres")
const CORE: Array[Vector2i] = [Vector2i.ZERO]


func _board() -> RealmBoard:
	var board: RealmBoard = BOARD_SCENE.instantiate()
	board.preview_in_editor = false
	add_child_autofree(board)
	return board


func _pier(steps: int = 1, anchor: Vector2i = Vector2i(2, 2)) -> PlacedWing:
	return PlacedWing.new(PIER, steps, anchor)


func test_the_pier_hexes_are_grouped_under_the_mooring_node() -> void:
	var board := _board()
	var pier := _pier()
	board.set_layout(CORE, [] as Array[PlacedWing], null, pier)
	var node := board.mooring_node()
	assert_not_null(node)
	for hex in pier.hexes():
		assert_true(board.hexes().has(hex))
		assert_eq(board.hex_space(hex).get_parent(), node)
	assert_eq(node.position, HexCoordinates.center_of(Vector2i(2, 2)))


func test_a_pier_in_hand_drops_its_spaces_and_keeps_its_node() -> void:
	var board := _board()
	board.set_layout(CORE, [] as Array[PlacedWing], null, _pier())
	var node := board.mooring_node()
	board.set_layout(CORE, [] as Array[PlacedWing], null, null)
	await wait_frames(1)
	assert_eq(board.space_count(), 1)
	assert_true(is_instance_valid(node))
	assert_eq(board.mooring_node(), node)


func test_a_moved_pier_reframes_its_node() -> void:
	var board := _board()
	var pier := _pier()
	board.set_layout(CORE, [] as Array[PlacedWing], null, pier)
	pier.anchor = Vector2i(3, 2)
	board.set_layout(CORE, [] as Array[PlacedWing], null, pier)
	assert_eq(board.mooring_node().position, HexCoordinates.center_of(Vector2i(3, 2)))
	assert_eq(board.mooring_node().drawn_at(), Vector2i(3, 2))


func test_the_ship_stands_on_its_berth_off_the_pier() -> void:
	var board := _board()
	var pier := _pier()
	board.set_layout(CORE, [] as Array[PlacedWing], null, pier)
	var ship: Node3D = board.mooring_node().get_node("Ship")
	var berth := Vector2i(2, 2) + HexCoordinates.rotate(Mooring.SHIP_BERTH, 1)
	assert_false(pier.hexes().has(berth), "the berth is open water")
	var expected := HexCoordinates.center_of(berth)
	assert_almost_eq(ship.global_position.x, expected.x, 0.001)
	assert_almost_eq(ship.global_position.z, expected.z, 0.001)


func test_the_berth_holds_a_ship() -> void:
	var board := _board()
	board.set_layout(CORE, [] as Array[PlacedWing], null, _pier())
	assert_true(board.mooring_node().ship() is Ship)


# The berth stands off the pier, touching only its far end, so the doubled ship has water round it.
func test_the_berth_stands_off_the_pier() -> void:
	var pier := PIER.offsets
	var touching := 0
	for direction in HexCoordinates.DIRECTIONS:
		if pier.has(Mooring.SHIP_BERTH + direction):
			touching += 1
	assert_false(pier.has(Mooring.SHIP_BERTH), "the berth is open water")
	assert_eq(touching, 1, "it touches the pier at one hex only")


# The ship floats below the deck's underside, so the deck and the rock hide its wake where the wake
# reaches under them, rather than the wake's glow washing over their tops.
func test_the_waterline_lies_below_the_deck() -> void:
	assert_lt(Mooring.SHIP_HEIGHT, -PierSpace.DECK_THICKNESS)


# Moored at twice the model's authored size, hull, sails and wake together.
func test_the_ship_is_moored_at_double_size() -> void:
	var board := _board()
	board.set_layout(CORE, [] as Array[PlacedWing], null, _pier())
	var ship := board.mooring_node().ship()
	assert_almost_eq(ship.scale, Vector3.ONE * 2.0, Vector3.ONE * 0.001)
	assert_eq(Mooring.SHIP_SCALE, 2.0)


# The ship's own forward is +Z, so at every turn of the pier it heads out along the stem.
func test_the_ship_faces_along_the_stem() -> void:
	for steps in 6:
		var board := _board()
		board.set_layout(CORE, [] as Array[PlacedWing], null, _pier(steps, Vector2i(4, 4)))
		var heading := board.mooring_node().ship().global_basis.z.normalized()
		var stem := HexCoordinates.center_of(HexCoordinates.rotate(Vector2i(0, 1), steps))
		assert_almost_eq(heading, stem.normalized(), Vector3.ONE * 0.01, "turned %d" % steps)


# Moored as it floats, sails folded and doubled, the ship lies over no pier hex but the far end its
# berth touches, where its bow tucks under the deck; at every turn of the pier.
# https://github.com/snackpackgames/cosmicparade/issues/299
func test_the_moored_ship_clears_every_pier_hex_but_the_far_end() -> void:
	var anchor := Vector2i(4, 4)
	for steps in 6:
		var pier := _pier(steps, anchor)
		var board := _board()
		board.set_layout(CORE, [] as Array[PlacedWing], null, pier)
		var ship := board.mooring_node().ship()
		assert_eq(ship.sail_open_amount(), 0.0, "turned %d, the sails are folded" % steps)
		var footprint := _footprint(ship)
		var berth := anchor + HexCoordinates.rotate(Mooring.SHIP_BERTH, steps)
		for hex in pier.hexes():
			if HexCoordinates.neighbors(berth).has(hex):
				continue
			var overlap := Geometry2D.intersect_polygons(footprint, _hexagon(hex))
			assert_true(overlap.is_empty(), "turned %d, the ship lies over %s" % [steps, hex])


# The ship's outline on the water: the box round every mesh but the wake, taken in the ship's own
# frame so a turned ship is not bloated, then laid flat in world space.
func _footprint(ship: Ship) -> PackedVector2Array:
	var to_ship := ship.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		if mesh.name == &"Wake":
			continue
		var part := (to_ship * mesh.global_transform) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var outline := PackedVector2Array()
	for corner in [
		Vector2(box.position.x, box.position.z),
		Vector2(box.end.x, box.position.z),
		Vector2(box.end.x, box.end.z),
		Vector2(box.position.x, box.end.z),
	]:
		var world := ship.global_transform * Vector3(corner.x, 0.0, corner.y)
		outline.append(Vector2(world.x, world.z))
	return outline


func _hexagon(hex: Vector2i) -> PackedVector2Array:
	var center := HexCoordinates.center_of(hex)
	var outline := PackedVector2Array()
	for corner in 6:
		var angle := deg_to_rad(60.0 * corner)
		var reach := Vector2(cos(angle), sin(angle)) * HexCoordinates.CIRCUMRADIUS
		outline.append(Vector2(center.x, center.z) + reach)
	return outline


func test_the_attach_rule_follows_the_geometry() -> void:
	var geometry := RealmGeometry.new()
	geometry.moor(PIER, RealmGeometry.MOORING_START_STEPS, RealmGeometry.MOORING_START_ANCHOR)
	geometry.lift_mooring()
	var rule := MooringAttachRule.new(geometry)
	var none: Array[Vector2i] = []
	assert_true(rule.judge(none, 2, Vector2i(4, -2)).allowed)
	assert_false(rule.judge(none, 5, Vector2i(4, -2)).allowed, "a stem pointing inward")


# --- Posts and cosmic puddles. https://github.com/snackpackgames/cosmicparade/issues/285

func _key(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x * 1000.0), roundi(point.z * 1000.0))


func _corners(hexes: Array[Vector2i]) -> Dictionary:
	var corners := {}
	for hex in hexes:
		for offset in HexCoordinates.corner_offsets():
			corners[_key(HexCoordinates.center_of(hex) + offset)] = true
	return corners


func _flat_tops(pier: PlacedWing) -> Dictionary[Vector2i, float]:
	var tops: Dictionary[Vector2i, float] = {}
	for hex in pier.hexes():
		tops[hex] = 0.0
	return tops


func _flat_board(hexes: Array[Vector2i], height: float = 0.0) -> Dictionary[Vector2i, float]:
	var tops: Dictionary[Vector2i, float] = {}
	for hex in hexes:
		tops[hex] = height
	return tops


func _laid(
	tops_for: Callable, board_hexes: Array[Vector2i], rock_height: float = 0.0
) -> Mooring:
	var board := _board()
	var pier := _pier()
	board.set_layout(CORE, [] as Array[PlacedWing], null, pier)
	var node := board.mooring_node()
	var board_tops := _flat_board(board_hexes, rock_height)
	var deck_tops: Dictionary[Vector2i, float] = tops_for.call(pier)
	board_tops.merge(deck_tops, true)
	node.lay_posts(deck_tops, board_tops)
	return node


func _post_top(post: MeshInstance3D) -> float:
	return post.global_position.y + (post.mesh as CylinderMesh).height / 2.0


func _post_bottom(post: MeshInstance3D) -> float:
	return post.global_position.y - (post.mesh as CylinderMesh).height / 2.0


func test_a_lone_pier_has_a_post_on_every_unique_corner() -> void:
	var pier := _pier()
	var node := _laid(_flat_tops, pier.hexes())
	var seen := {}
	for post in node.posts():
		var key := _key(post.global_position)
		assert_false(seen.has(key), "one post per corner")
		seen[key] = true
	assert_eq(node.posts().size(), _corners(pier.hexes()).size())


func test_no_post_stands_against_the_rock() -> void:
	var pier := _pier()
	var rock := HexCoordinates.disc(Vector2i.ZERO, 3)
	var board_hexes: Array[Vector2i] = rock.duplicate()
	board_hexes.append_array(pier.hexes())
	var node := _laid(_flat_tops, board_hexes)
	assert_gt(node.posts().size(), 0)
	var rock_corners := _corners(rock)
	for post in node.posts():
		assert_false(rock_corners.has(_key(post.global_position)), "no post at the rock")
	assert_lt(node.posts().size(), _corners(pier.hexes()).size(), "the root's rock side has none")


func test_every_post_reaches_the_board_base() -> void:
	var node := _laid(_flat_tops, _pier().hexes())
	for post in node.posts():
		assert_almost_eq(_post_bottom(post), HexSpace.BASE_Y, 0.001)
		assert_almost_eq(_post_top(post), -PierSpace.DECK_THICKNESS, 0.001)


func test_a_post_meets_the_highest_deck_at_its_corner() -> void:
	var pier := _pier()
	var raised := pier.hexes()[2]
	var tops := func(placed: PlacedWing) -> Dictionary[Vector2i, float]:
		var result := _flat_tops(placed)
		result[raised] = 0.5
		return result
	var node := _laid(tops, pier.hexes())
	var raised_corners := _corners([raised] as Array[Vector2i])
	var checked := 0
	for post in node.posts():
		if raised_corners.has(_key(post.global_position)):
			assert_almost_eq(_post_top(post), 0.5 - PierSpace.DECK_THICKNESS, 0.001)
			checked += 1
	assert_eq(checked, 6, "all six of the raised hex's corners")


func test_every_post_stands_in_a_puddle() -> void:
	var node := _laid(_flat_tops, _pier().hexes())
	assert_eq(node.puddles().size(), node.posts().size())
	var feet := {}
	for post in node.posts():
		feet[_key(post.global_position)] = true
	for puddle in node.puddles():
		assert_true(feet.has(_key(puddle.global_position)), "under a post")
		assert_almost_eq(puddle.global_position.y, HexSpace.BASE_Y - 0.01, 0.001)
		assert_eq(puddle.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func test_laying_again_replaces_the_posts() -> void:
	var pier := _pier()
	var node := _laid(_flat_tops, pier.hexes())
	var first := node.posts().size()
	node.lay_posts(_flat_tops(pier), _flat_tops(pier))
	await wait_process_frames(1)
	assert_eq(node.posts().size(), first)
	assert_eq(node.get_node("Posts").get_child_count(), first * 2, "posts and puddles, once")


func test_posts_of_one_length_share_a_mesh_and_every_puddle_shares_one() -> void:
	var node := _laid(_flat_tops, _pier().hexes())
	for post in node.posts():
		assert_same(post.mesh, node.posts()[0].mesh)
	for puddle in node.puddles():
		assert_same(puddle.mesh, node.puddles()[0].mesh)
		assert_same(puddle.material_override, node.puddles()[0].material_override)


func test_the_posts_wear_the_boards_pier_edge_material() -> void:
	var node := _laid(_flat_tops, _pier().hexes())
	for post in node.posts():
		assert_same(post.material_override, node.post_material)
	assert_not_null(node.post_material)


func test_a_raised_deck_posts_down_to_the_rock_it_floats_above() -> void:
	var pier := _pier()
	var rock := HexCoordinates.disc(Vector2i.ZERO, 3)
	var board_hexes: Array[Vector2i] = rock.duplicate()
	board_hexes.append_array(pier.hexes())
	var raised := func(placed: PlacedWing) -> Dictionary[Vector2i, float]:
		var result := _flat_tops(placed)
		for hex in result:
			result[hex] = 0.35
		return result
	var node := _laid(raised, board_hexes)
	var rock_corners := _corners(rock)
	var checked := 0
	for post in node.posts():
		if rock_corners.has(_key(post.global_position)):
			assert_almost_eq(_post_bottom(post), 0.0, 0.001, "stands on the rock top")
			assert_almost_eq(_post_top(post), 0.35 - PierSpace.DECK_THICKNESS, 0.001)
			checked += 1
	assert_gt(checked, 0, "the root's rock side now has posts")
	assert_eq(node.puddles().size(), node.posts().size() - checked, "none on the rock")


func test_a_rock_as_high_as_the_deck_underside_still_holds_it() -> void:
	var pier := _pier()
	var rock := HexCoordinates.disc(Vector2i.ZERO, 3)
	var board_hexes: Array[Vector2i] = rock.duplicate()
	board_hexes.append_array(pier.hexes())
	var node := _laid(_flat_tops, board_hexes, -PierSpace.DECK_THICKNESS)
	var rock_corners := _corners(rock)
	for post in node.posts():
		assert_false(rock_corners.has(_key(post.global_position)), "no post at the rock")


func _moored_ship() -> Mooring:
	var board := _board()
	board.set_layout(CORE, [] as Array[PlacedWing], null, _pier())
	var node := board.mooring_node()
	node.sail_seconds = 0.0
	return node


func test_sailing_out_takes_the_ship_off_its_berth_and_hides_it() -> void:
	var node := _moored_ship()
	var berth := node.ship().position
	await node.sail_out()
	assert_gt(node.ship().position.distance_to(berth), 10.0)
	assert_eq(node.ship().shown(), 0.0)
	assert_true(node.ship().is_departing(), "the sails are open")


func test_sailing_in_returns_the_ship_to_the_exact_berth() -> void:
	var node := _moored_ship()
	var berth := node.ship().position
	await node.sail_out()
	await node.sail_in()
	assert_eq(node.ship().position, berth)
	assert_eq(node.ship().shown(), 1.0)
	assert_false(node.ship().is_departing(), "the sails fold")


func test_the_ship_glides_out_along_its_own_heading() -> void:
	var node := _moored_ship()
	var berth := node.ship().position
	await node.sail_out()
	var gone := (node.ship().position - berth).normalized()
	assert_almost_eq(gone, node.ship().basis.z.normalized(), Vector3.ONE * 0.001)
