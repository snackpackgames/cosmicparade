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


func test_the_attach_rule_follows_the_geometry() -> void:
	var geometry := RealmGeometry.new()
	geometry.moor(PIER, RealmGeometry.MOORING_START_STEPS, RealmGeometry.MOORING_START_ANCHOR)
	geometry.lift_mooring()
	var rule := MooringAttachRule.new(geometry)
	var none: Array[Vector2i] = []
	assert_true(rule.judge(none, 2, Vector2i(4, -2)).allowed)
	assert_false(rule.judge(none, 5, Vector2i(4, -2)).allowed, "a stem pointing inward")
