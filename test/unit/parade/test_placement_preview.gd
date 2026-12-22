extends GutTest

const FOREST := Domain.Kind.FOREST


func _put(board: ParadeBoard, hex: Vector2i) -> void:
	board.put(PlacedTile.create(ParadeTestTiles.tile([FOREST]), hex))


func _projector() -> Tile:
	var project := ProjectAction.new()
	project.where = ParadeTestTiles.place(TileWhere.Reach.ADJACENT)
	project.whose = ParadeTestTiles.whose()
	return ParadeTestTiles.tile([FOREST], {"front": project})


func _blighted_board() -> ParadeBoard:
	return ParadeBoard.new(3, [Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])


func test_it_lights_only_new_overlaps() -> void:
	var board := ParadeBoard.new(3, [] as Array[Vector2i])
	_put(board, Vector2i(-3, 0))
	_put(board, Vector2i(-3, 1))
	_put(board, Vector2i.ZERO)
	var preview := PlacementPreview.of(board, ParadeTestTiles.tile([FOREST]), Vector2i(1, 0))
	assert_eq(preview.shapes.size(), 1)
	assert_eq(preview.shapes[0].hexes, [Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])


func test_it_counts_the_front_projection_and_the_blessing() -> void:
	var board := _blighted_board()
	assert_eq(PlacementPreview.of(board, _projector(), Vector2i.ZERO).cleansed, [Vector2i(1, 0)])
	board.leave_blessing(Vector2i.ZERO)
	assert_eq(
		PlacementPreview.of(board, _projector(), Vector2i.ZERO).cleansed,
		[Vector2i(1, 0), Vector2i(2, 0)],
	)


func test_it_changes_nothing() -> void:
	var board := _blighted_board()
	board.leave_blessing(Vector2i.ZERO)
	PlacementPreview.of(board, _projector(), Vector2i.ZERO)
	assert_null(board.tile_at(Vector2i.ZERO))
	assert_true(board.has_blessing(Vector2i.ZERO))
	assert_true(board.is_blighted(Vector2i(1, 0)))
	assert_eq(board.domains_on(Vector2i(1, 0)), [])


func test_an_occupied_hex_previews_nothing_and_keeps_its_tile() -> void:
	var board := _blighted_board()
	_put(board, Vector2i.ZERO)
	var standing := board.tile_at(Vector2i.ZERO)
	var preview := PlacementPreview.of(board, _projector(), Vector2i.ZERO)
	assert_eq(preview.cleansed, [] as Array[Vector2i])
	assert_eq(board.tile_at(Vector2i.ZERO), standing)
