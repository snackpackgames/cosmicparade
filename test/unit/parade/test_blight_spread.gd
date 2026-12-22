extends GutTest


func _first_board() -> ParadeBoard:
	return (load(ParadeGround.FIRST_PATH) as ParadeGround).board()


func _put(board: ParadeBoard, hex: Vector2i) -> void:
	board.put(PlacedTile.create(ParadeTestTiles.tile([Domain.Kind.FOREST]), hex))


func test_the_most_surrounded_go_first() -> void:
	assert_eq(BlightSpread.next(_first_board(), 2), [Vector2i(-2, 0), Vector2i(-2, 2)])


func test_held_hexes_are_warded() -> void:
	var board := _first_board()
	_put(board, Vector2i(-2, 0))
	assert_eq(BlightSpread.next(board, 2), [Vector2i(-2, 2), Vector2i(0, -2)])


func test_it_takes_what_it_can_and_stalls() -> void:
	var board := ParadeBoard.new(1, [Vector2i(1, 0)] as Array[Vector2i])
	for hex in board.hexes:
		if hex != Vector2i(1, 0) and hex != Vector2i(0, 1):
			_put(board, hex)
	assert_eq(BlightSpread.next(board, 2), [Vector2i(0, 1)])
	_put(board, Vector2i(0, 1))
	assert_eq(BlightSpread.next(board, 2), [])


func test_it_changes_nothing() -> void:
	var board := _first_board()
	BlightSpread.next(board, 2)
	assert_false(board.is_blighted(Vector2i(-2, 0)))
