extends GutTest

const FOREST := Domain.Kind.FOREST
const FLAME := Domain.Kind.FLAME


func _board(radius := 3, blight: Array[Vector2i] = []) -> ParadeBoard:
	return ParadeBoard.new(radius, blight)


func _put(board: ParadeBoard, domains: Array, hex: Vector2i) -> PlacedTile:
	var placed := PlacedTile.create(ParadeTestTiles.tile(domains), hex)
	board.put(placed)
	return placed


func _square(board: ParadeBoard, a: Vector2i, b: Vector2i) -> ParadeShape:
	for shape in board.shapes:
		if shape.hexes == ParadeLattice.in_order([a, b] as Array[Vector2i]):
			return shape
	return null


func test_a_tile_carries_its_clay_domains_on_either_face() -> void:
	var board := _board()
	var placed := _put(board, [FOREST], Vector2i.ZERO)
	assert_eq(board.domains_on(Vector2i.ZERO), [0])
	placed.front_up = false
	assert_eq(board.domains_on(Vector2i.ZERO), [0])


func test_a_projection_reaches_its_steps() -> void:
	var board := _board()
	var placed := _put(board, [FOREST], Vector2i.ZERO)
	placed.projection_steps = 1
	assert_eq(board.domains_on(Vector2i(1, 0)), [0])
	assert_eq(board.domains_on(Vector2i(2, 0)), [])


func test_a_zone_outlives_its_tile() -> void:
	var board := _board()
	board.add_zone(Vector2i.ZERO, 1, FLAME)
	assert_eq(board.domains_on(Vector2i(0, 1)), [4])


func test_two_domains_meld_and_one_shared_domain_burgeons() -> void:
	var board := _board()
	_put(board, [FOREST], Vector2i.ZERO)
	var flame := _put(board, [FLAME], Vector2i(1, 0))
	var square := _square(board, Vector2i.ZERO, Vector2i(1, 0))
	assert_eq(board.distinct_domains(square), 2)
	assert_true(board.is_meld(square))
	assert_eq(board.burgeon_domains(square), [])
	board.remove(flame)
	_put(board, [FOREST, FLAME], Vector2i(1, 0))
	assert_true(board.is_meld(square))
	assert_eq(board.burgeon_domains(square), [0])


func test_an_empty_hex_never_fuses() -> void:
	var board := _board()
	_put(board, [FOREST], Vector2i.ZERO)
	for shape in board.shapes:
		if shape.hexes.has(Vector2i.ZERO):
			assert_eq(board.distinct_domains(shape), 0)


func test_a_domain_cleanses_its_hex() -> void:
	var board := _board(3, [Vector2i(1, 0)] as Array[Vector2i])
	assert_true(board.is_blighted(Vector2i(1, 0)))
	_put(board, [FOREST], Vector2i(1, 0))
	assert_eq(board.cleanse_held(), [Vector2i(1, 0)])
	assert_false(board.is_blighted(Vector2i(1, 0)))


func test_clean_percent() -> void:
	var board := _board(3, HexCoordinates.ring(Vector2i.ZERO, 3))
	assert_almost_eq(board.clean_percent(), 51.35, 0.1)


func test_a_blessing_is_used_once() -> void:
	var board := _board()
	board.leave_blessing(Vector2i.ZERO)
	assert_true(board.has_blessing(Vector2i.ZERO))
	assert_true(board.use_blessing(Vector2i.ZERO))
	assert_false(board.use_blessing(Vector2i.ZERO))


func test_domain_shares() -> void:
	var board := _board()
	_put(board, [FOREST], Vector2i.ZERO).projection_steps = 1
	var shares := board.domain_shares()
	assert_eq(shares.keys(), [0])
	assert_almost_eq(shares[0], 7.0 / 37.0, 0.001)


func test_tiles_are_in_hex_order() -> void:
	var board := _board()
	_put(board, [FOREST], Vector2i(1, 0))
	_put(board, [FOREST], Vector2i(-1, 1))
	_put(board, [FOREST], Vector2i(0, 0))
	var hexes := board.tiles().map(func(placed: PlacedTile) -> Vector2i: return placed.hex)
	assert_eq(hexes, [Vector2i(-1, 1), Vector2i(0, 0), Vector2i(1, 0)])


func test_a_tile_leaves_after_its_second_flip() -> void:
	var placed := PlacedTile.create(ParadeTestTiles.tile([FOREST]), Vector2i.ZERO)
	placed.flips = 1
	assert_false(placed.is_leaving())
	placed.flips = 2
	assert_true(placed.is_leaving())
