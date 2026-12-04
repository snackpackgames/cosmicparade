extends GutTest
## What the realm board offers whatever draws on it: when it rebuilt, and which hexes it holds.
## https://github.com/snackpackgames/cosmicparade/issues/191

const BOARD_SCENE := preload("res://realm/board/realm_board.tscn")
const CORE_HEXES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]


func _board(zones: Array[InfluenceZone]) -> RealmBoard:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	board.zones = zones
	board.set_layout(CORE_HEXES, [] as Array[PlacedWing], null)
	return board


func test_rebuild_and_set_layout_each_emit_rebuilt_once() -> void:
	var board := _board([] as Array[InfluenceZone])
	watch_signals(board)
	board.rebuild([Vector2i.ZERO] as Array[Vector2i])
	assert_signal_emit_count(board, "rebuilt", 1)
	board.set_layout(HexCoordinates.disc(Vector2i.ZERO, 2), [] as Array[PlacedWing], null)
	assert_signal_emit_count(board, "rebuilt", 2)


func test_hexes_lists_every_space_the_board_holds() -> void:
	var board := _board([] as Array[InfluenceZone])
	var hexes := board.hexes()
	hexes.sort()
	var expected := CORE_HEXES.duplicate()
	expected.sort()
	assert_eq(hexes, expected)
