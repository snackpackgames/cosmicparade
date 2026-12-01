extends GutTest

const SCENE := preload("res://realm/board/wing.tscn")
const TRIANGLE := preload("res://data/realm/wing_shape/triangle.tres")


func _wing(anchor: Vector2i, steps: int) -> Wing:
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(PlacedWing.new(TRIANGLE, steps, anchor))
	return node


func test_a_wing_sits_at_its_anchor() -> void:
	var node := _wing(Vector2i(5, -1), 0)
	var centre := HexCoordinates.center_of(Vector2i(5, -1))
	assert_almost_eq(node.position.x, centre.x, 0.0001)
	assert_almost_eq(node.position.z, centre.z, 0.0001)
	assert_almost_eq(node.position.y, 0.0, 0.0001, "height belongs to a hex, not a wing")


func test_a_wing_names_itself_after_its_figure() -> void:
	assert_eq(_wing(Vector2i.ZERO, 0).name, "Triangle", "the tree should read, not enumerate")


func test_a_wing_remembers_which_placed_wing_it_is() -> void:
	var placed := PlacedWing.new(TRIANGLE, 2, Vector2i(3, 1))
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(placed)
	assert_eq(node.wing, placed, "identity is how the board matches a wing to its node")
	assert_eq(node.anchor(), Vector2i(3, 1))
	assert_eq(node.drawn_at(), Vector2i(3, 1), "it is drawn where its wing is")


## A relocation re-anchors the same `PlacedWing`, so the wing moves before the node does. The
## board reads the gap to know the node has to follow.
func test_a_wing_knows_where_it_is_drawn_as_against_where_its_wing_has_gone() -> void:
	var placed := PlacedWing.new(TRIANGLE, 0, Vector2i(3, 1))
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(placed)
	placed.anchor = Vector2i(-2, 4)
	assert_eq(node.drawn_at(), Vector2i(3, 1), "the node has not moved yet")
	assert_eq(node.anchor(), Vector2i(-2, 4), "but its wing has")
	node.configure(placed)
	assert_eq(node.drawn_at(), Vector2i(-2, 4), "and now it has followed")


# --- Carrying a wing: the same verb as a piece, through the wing's own carriable.


func _disc() -> WingShape:
	return load("res://data/realm/wing_shape/disc.tres")


func _stool() -> Furniture:
	return load("res://data/realm/furniture/mushroom_stool.tres")


func _bench() -> Furniture:
	return load("res://data/realm/furniture/fern_bench.tres")


func _board_with_a_wing() -> RealmState:
	var geometry := RealmGeometry.new()
	geometry.swell()
	geometry.swell()
	geometry.attach(_disc(), 0, Vector2i(7, -1))
	return RealmState.new(geometry)


# The node the board would draw this wing with, readied to carry it.
func _lifted_wing(state: RealmState, index: int, grabbed: Vector2i) -> Wing:
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(state.geometry.wings[index])
	node.begin_carry(state, index, grabbed)
	return node


# A wing the realm has just bought: a node with no hexes on the board.
func _bought_wing(state: RealmState, shape: WingShape) -> Wing:
	var node: Wing = add_child_autofree(Wing.create_unattached(shape))
	node.begin_carry(state, -1, Vector2i.ZERO)
	return node


func _place(
	state: RealmState, definition: PieceDefinition, hexes: Array[Vector2i]
) -> BoardPiece:
	var piece: BoardPiece = autofree(BoardPiece.create(definition, state))
	piece.set_pose(0, hexes)
	state.place(piece)
	return piece


# (7, -1) and (1, 6) are legal disc anchors against a radius-5 core, and most hexes
# are not: a disc centred in ring 6 always reaches a ring-5 hex and so overlaps the
# core, while one centred further out does not touch it at all. These two sit in ring
# 7 with their inner pair in ring 6, edge-adjacent to ring 5. If a test here fails,
# fix the code — do not move the anchor.


func test_a_wing_cycles_only_its_distinct_orientations() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/61
	var state := _board_with_a_wing()
	assert_eq(_bought_wing(state, _disc()).carriable().orientation_count, 1)
	var trapezoid: WingShape = load("res://data/realm/wing_shape/trapezoid.tres")
	assert_eq(_bought_wing(state, trapezoid).carriable().orientation_count, 6)


func test_a_wing_projects_no_influence() -> void:
	var node := _bought_wing(_board_with_a_wing(), _disc())
	assert_null(node.get_node_or_null(NodePath(BoardPiece.PROJECTOR)))


func test_a_wing_asks_nothing_of_the_ground_it_lands_on() -> void:
	var node := _bought_wing(_board_with_a_wing(), _disc())
	assert_eq(node.carriable().describe_requirements(), [] as Array[CarryRequirement])


func test_a_wing_must_land_edge_adjacent_to_the_board() -> void:
	var carriable := _bought_wing(_board_with_a_wing(), _disc()).carriable()
	assert_false(carriable.verdict_at(Vector2i(20, 0), 0).allowed)
	assert_true(carriable.verdict_at(Vector2i(1, 6), 0).allowed)


func test_a_wing_may_not_land_on_the_board() -> void:
	var carriable := _bought_wing(_board_with_a_wing(), _disc()).carriable()
	assert_false(carriable.verdict_at(Vector2i.ZERO, 0).allowed)


func test_a_refused_siting_marks_the_whole_figure_and_no_requirement() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/62 -- a wing has no criteria,
	# so the requirement list has nothing to mark and stays hidden.
	var carriable := _bought_wing(_board_with_a_wing(), _disc()).carriable()
	var verdict := carriable.verdict_at(Vector2i(20, 0), 0)
	assert_eq(verdict.failing_hexes, carriable.hexes_at(Vector2i(20, 0), 0))
	assert_eq(verdict.failing_requirements, [] as Array[CarryRequirement])


func test_a_wing_carries_the_furniture_standing_wholly_on_it() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/53
	var state := _board_with_a_wing()
	_place(state, _stool(), [Vector2i(7, -1)] as Array[Vector2i])
	var node := _lifted_wing(state, 0, Vector2i(7, -1))
	node.carriable().lift()
	assert_null(state.occupant_at(Vector2i(7, -1)))
	node.carriable().commit(Vector2i(1, 6), 0)
	assert_not_null(state.occupant_at(Vector2i(1, 6)), "it travelled with the wing")
	assert_eq(node.displaced, [] as Array[BoardPiece], "nothing was straddling")


# Review Focus 3: what rides a wing is moved, not rebuilt.
func test_a_piece_riding_a_moved_wing_is_the_same_node() -> void:
	var state := _board_with_a_wing()
	var stool := _place(state, _stool(), [Vector2i(7, -1)] as Array[Vector2i])
	var node := _lifted_wing(state, 0, Vector2i(7, -1))
	node.carriable().lift()
	node.carriable().commit(Vector2i(1, 6), 0)
	assert_eq(state.occupant_at(Vector2i(1, 6)), stool, "the node that stood on it")
	assert_eq(stool.hexes, [Vector2i(1, 6)] as Array[Vector2i], "re-posed where it landed")
	assert_eq(state.placements.size(), 1, "and nothing else stands")


func test_a_piece_straddling_the_seam_is_returned_to_the_player() -> void:
	var state := _board_with_a_wing()
	var hexes := Footprint.occupied(Footprint.Shape.PAIR, 0, Vector2i(6, -1), Vector2i(1, 0))
	var straddler := _place(state, _bench(), hexes)
	var node := _lifted_wing(state, 0, Vector2i(7, -1))
	node.carriable().lift()
	node.carriable().commit(Vector2i(1, 6), 0)
	assert_eq(node.displaced, [straddler] as Array[BoardPiece], "lifted off rather than forbidden")
	assert_null(state.occupant_at(Vector2i(6, -1)))


func test_relocating_a_wing_never_loses_hexes() -> void:
	var state := _board_with_a_wing()
	var before := state.geometry.hexes().size()
	var node := _lifted_wing(state, 0, Vector2i(7, -1))
	node.carriable().lift()
	node.carriable().commit(Vector2i(1, 6), 0)
	assert_eq(state.geometry.hexes().size(), before)


func test_the_grabbed_hex_stays_under_the_target() -> void:
	# The pivot is the grab hex, as it is for furniture, so a wing grabbed by its rim
	# does not jump in the hand. https://github.com/snackpackgames/cosmicparade/issues/56
	var state := _board_with_a_wing()
	var node := _lifted_wing(state, 0, Vector2i(6, -1))
	node.carriable().lift()
	assert_true(node.carriable().hexes_at(Vector2i(0, 6), 0).has(Vector2i(0, 6)))


func test_cancelling_puts_the_wing_and_everything_on_it_back() -> void:
	var state := _board_with_a_wing()
	var geometry := state.geometry
	_place(state, _stool(), [Vector2i(7, -1)] as Array[Vector2i])
	var straddler := _place(
		state,
		_bench(),
		Footprint.occupied(Footprint.Shape.PAIR, 0, Vector2i(6, -1), Vector2i(1, 0))
	)
	var node := _lifted_wing(state, 0, Vector2i(7, -1))
	node.carriable().lift()
	node.carriable().restore()
	assert_eq(geometry.hexes().size(), 98, "the wing is back")
	assert_true(geometry.has_hex(Vector2i(7, -1)), "at its original anchor")
	assert_not_null(state.occupant_at(Vector2i(7, -1)), "and so is what stood on it")
	assert_eq(
		state.occupant_at(Vector2i(6, -1)), straddler, "cancel means the straddler never moved"
	)
	assert_eq(node.displaced, [] as Array[BoardPiece], "nothing was returned to the player")


func test_a_lift_that_would_orphan_the_board_leaves_everything_alone() -> void:
	# Ruling 1: wings chain, so lifting the one another hangs off would float hexes.
	var geometry := RealmGeometry.new()
	geometry.swell()
	geometry.swell()
	geometry.attach(_disc(), 0, Vector2i(7, -1))
	geometry.attach(_disc(), 0, Vector2i(10, -2))
	var state := RealmState.new(geometry)
	_place(state, _stool(), [Vector2i(7, -1)] as Array[Vector2i])
	assert_false(geometry.can_lift_wing(0), "the outer wing hangs off this one")
	_lifted_wing(state, 0, Vector2i(7, -1)).carriable().lift()
	assert_eq(geometry.hexes().size(), 105, "the board is untouched")
	assert_not_null(state.occupant_at(Vector2i(7, -1)), "and so is what stands on it")


func test_a_wing_turned_in_hand_turns_what_stands_on_it() -> void:
	# The travellers keep the same offsets relative to the wing, so a wing laid down a
	# turn further round carries its furniture round with it.
	# https://github.com/snackpackgames/cosmicparade/issues/53
	var geometry := RealmGeometry.new()
	geometry.swell()
	geometry.swell()
	geometry.attach(TRIANGLE, 0, Vector2i(6, 0))
	var state := RealmState.new(geometry)
	_place(state, _stool(), [Vector2i(8, 0)] as Array[Vector2i])
	var node := _lifted_wing(state, 0, Vector2i(6, 0))
	node.carriable().lift()
	node.carriable().commit(Vector2i(6, 0), 1)
	var expected := Vector2i(6, 0) + HexCoordinates.rotate(Vector2i(2, 0), 1)
	assert_not_null(state.occupant_at(expected), "it rode round with the ground")
	assert_eq(state.occupant_at(expected).orientation, 1, "and turned with it")


# Review Focus 5: criteria are a gate checked once, never re-checked.
func test_a_wing_landing_beside_a_rim_piece_leaves_it_exactly_where_it_is() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/30 -- the board can
	# legally hold states it cannot produce.
	var geometry := RealmGeometry.new()
	geometry.swell()
	geometry.swell()
	var state := RealmState.new(geometry)
	var stone: Furniture = load("res://data/realm/furniture/standing_stone.tres")
	var piece := _place(state, stone, [Vector2i(5, 0)] as Array[Vector2i])
	assert_true(geometry.is_edge_hex(Vector2i(5, 0)), "placed on the rim under require_edge")
	var node := _bought_wing(state, _disc())
	node.carriable().lift()
	node.carriable().commit(Vector2i(7, -1), 0)
	assert_eq(geometry.wings.size(), 1, "the wing landed")
	assert_eq(state.occupant_at(Vector2i(5, 0)), piece, "still there, never re-validated")


func test_cancelling_puts_the_wing_back_at_the_orientation_it_was_lifted_at() -> void:
	var geometry := RealmGeometry.new()
	geometry.swell()
	geometry.swell()
	geometry.attach(TRIANGLE, 2, Vector2i(6, 0))
	var state := RealmState.new(geometry)
	var node := _lifted_wing(state, 0, Vector2i(6, 0))
	node.carriable().lift()
	node.carriable().restore()
	assert_eq(geometry.hexes().size(), 97)
	assert_true(
		geometry.has_hex(Vector2i(6, -2)),
		"the turned figure is back, not the one the shape is authored at"
	)


## A cancelled carry must put the same wing back where it was, not a copy of it -- otherwise the
## node keyed to it is orphaned by a move the player did not make.
func test_cancelling_a_carry_restores_the_same_wing() -> void:
	var state := _board_with_a_wing()
	var wing := state.geometry.wings[0]
	var anchor := wing.anchor
	var node := _lifted_wing(state, 0, wing.anchor)
	node.carriable().lift()
	node.carriable().restore()
	assert_eq(state.geometry.wings[-1], wing, "the identical object")
	assert_eq(wing.anchor, anchor, "back where it started")


func test_committing_a_move_keeps_the_same_wing() -> void:
	var state := _board_with_a_wing()
	var wing := state.geometry.wings[0]
	var node := _lifted_wing(state, 0, wing.anchor)
	node.carriable().lift()
	node.carriable().commit(Vector2i(1, 6), 0)
	assert_eq(state.geometry.wings[-1], wing, "a relocation moves a wing, it does not replace it")


func test_a_bought_wing_announces_the_wing_it_became() -> void:
	var state := _board_with_a_wing()
	var node := _bought_wing(state, _disc())
	watch_signals(node)
	node.carriable().lift()
	node.carriable().commit(Vector2i(1, 6), 0)
	assert_signal_emitted_with_parameters(node, "attached", [state.geometry.wings.back()])


func test_a_wing_carried_twice_reacts_to_each_carry_once() -> void:
	# The node outlives its carries, so its handlers must not pile up: a second carry that
	# answered twice would lift the wing it had already lifted.
	var state := _board_with_a_wing()
	var node := _lifted_wing(state, 0, Vector2i(7, -1))
	node.carriable().lift()
	node.carriable().restore()
	node.begin_carry(state, 0, Vector2i(7, -1))
	node.carriable().lift()
	node.carriable().commit(Vector2i(1, 6), 0)
	assert_eq(node.carriable().detached.get_connections().size(), 1)
	assert_eq(state.geometry.hexes().size(), 98, "one wing, moved once")


func test_a_held_wing_draws_its_ghost_and_has_no_collision() -> void:
	var node := _bought_wing(_board_with_a_wing(), _disc())
	var ghost: PrismStack = node.get_node("Ghost")
	node.carriable().hold(node.carriable().hexes_at(Vector2i(20, 0), 0), CarryVerdict.new(false))
	assert_eq(ghost.prism_count(), _disc().offsets.size())
	assert_eq(ghost.collision_layer, 0)
	for child in ghost.get_children():
		assert_false(child is CollisionShape3D, "not solid")
	var tint := (ghost.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	assert_eq(tint.albedo_color, BoardPiece.REFUSED_TINT)


func test_a_wing_set_down_or_restored_clears_its_ghost() -> void:
	var state := _board_with_a_wing()
	var node := _lifted_wing(state, 0, Vector2i(7, -1))
	var ghost: PrismStack = node.get_node("Ghost")
	node.carriable().lift()
	node.carriable().hold(node.carriable().hexes_at(Vector2i(1, 6), 0), CarryVerdict.new(true))
	node.carriable().restore()
	await wait_process_frames(1)
	assert_eq(ghost.prism_count(), 0, "restored")
	node.begin_carry(state, 0, Vector2i(7, -1))
	node.carriable().lift()
	node.carriable().hold(node.carriable().hexes_at(Vector2i(1, 6), 0), CarryVerdict.new(true))
	assert_gt(ghost.prism_count(), 0, "held again")
	node.carriable().commit(Vector2i(1, 6), 0)
	await wait_process_frames(1)
	assert_eq(ghost.prism_count(), 0, "set down")
