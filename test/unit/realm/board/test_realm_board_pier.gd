extends GutTest
## The Mooring's pier on the board: its hexes are plank decks, dressed in the deck's own materials
## wherever the board places or re-frames them, and stone again once a Swell makes them core.
## https://github.com/snackpackgames/cosmicparade/issues/285

const BOARD_SCENE := preload("res://realm/board/realm_board.tscn")
const LID_SHADER := preload("res://realm/board/lid_surface.gdshader")
const PIER_SHAPE := preload("res://data/realm/wing_shape/mooring_pier.tres")
const DECK_SHADER := preload("res://realm/board/pier_deck.gdshader")


func _pier_at(steps: int, anchor: Vector2i) -> PlacedWing:
	return PlacedWing.new(PIER_SHAPE, steps, anchor)


func _start_pier() -> PlacedWing:
	return _pier_at(RealmGeometry.MOORING_START_STEPS, RealmGeometry.MOORING_START_ANCHOR)


func _disc(radius: int) -> Array[Vector2i]:
	return HexCoordinates.disc(Vector2i.ZERO, radius)


func _moored_board(pier: PlacedWing) -> RealmBoard:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	board.set_layout(_disc(3), [] as Array[PlacedWing], null, pier)
	return board


func _lid_shader(board: RealmBoard, hex: Vector2i) -> Shader:
	var lid := board.hex_space(hex).get_node("%Lid") as MeshInstance3D
	return (lid.material_override as ShaderMaterial).shader


func test_pier_hexes_are_pier_spaces_and_the_core_is_stone() -> void:
	var pier := _start_pier()
	var board := _moored_board(pier)
	for hex in pier.hexes():
		assert_true(board.hex_space(hex) is PierSpace, "%s is a pier hex" % hex)
	assert_false(board.hex_space(Vector2i.ZERO) is PierSpace)


func test_a_pier_space_wears_the_deck_and_a_core_space_the_lid() -> void:
	var pier := _start_pier()
	var board := _moored_board(pier)
	assert_eq(_lid_shader(board, pier.anchor), DECK_SHADER)
	assert_eq(_lid_shader(board, Vector2i.ZERO), LID_SHADER)


func test_the_deck_is_turned_to_the_pier() -> void:
	var pier := _start_pier()
	var board := _moored_board(pier)
	for hex in pier.hexes():
		var lid := board.hex_space(hex).get_node("%Lid") as MeshInstance3D
		assert_almost_eq(
			float(lid.get_instance_shader_parameter("deck_turn")),
			PierSpace.deck_turn_for(RealmGeometry.MOORING_START_STEPS),
			0.0001
		)


# A ring Swell pushes the pier out one step along its stem: its old root becomes core.
func _swelled(board: RealmBoard, pier: PlacedWing) -> PlacedWing:
	var stem := HexCoordinates.rotate(Vector2i(0, 1), pier.steps)
	var pushed := _pier_at(pier.steps, pier.anchor + stem)
	board.set_layout(_disc(4), [] as Array[PlacedWing], null, pushed)
	return pushed


func test_a_swelled_pier_leaves_stone_behind() -> void:
	var pier := _start_pier()
	var board := _moored_board(pier)
	_swelled(board, pier)
	var old_root := board.hex_space(pier.anchor)
	assert_false(old_root is PierSpace, "the old root is core now")
	assert_eq(_lid_shader(board, pier.anchor), LID_SHADER)
	assert_eq(board.space_count(), 61 + 5)


func test_a_moved_pier_keeps_its_planks_after_a_reframe() -> void:
	var board := _moored_board(_start_pier())
	var pushed := _swelled(board, _start_pier())
	for hex in pushed.hexes():
		assert_true(board.hex_space(hex) is PierSpace, "%s" % hex)
		assert_eq(_lid_shader(board, hex), DECK_SHADER, "%s wears the deck" % hex)


func test_the_deck_follows_the_reading_layers() -> void:
	var pier := _start_pier()
	var board := _moored_board(pier)
	board.set_influence_layers(BoardMaterial.LAYER_GLAZE)
	var lid := board.hex_space(pier.anchor).get_node("%Lid") as MeshInstance3D
	assert_eq(
		(lid.material_override as ShaderMaterial).get_shader_parameter("influence_layers"),
		BoardMaterial.LAYER_GLAZE
	)


# Furniture's influence can raise a pier hex; its posts lengthen on the rebuild, not at the next
# layout.
func test_a_raised_pier_hex_lengthens_its_posts_on_rebuild() -> void:
	var pier := _start_pier()
	var board := _moored_board(pier)
	var raised := pier.hexes()[2]
	var zones: Array[InfluenceZone] = []
	for i in 3:
		zones.append(InfluenceZone.new(Domain.Kind.STONE, [raised]))
	board.zones = zones
	board.rebuild([raised] as Array[Vector2i])
	var top := board.hex_space(raised).top_height()
	assert_gt(top, 0.0, "the zones raised it")
	var corners := {}
	for offset in HexCoordinates.corner_offsets():
		var corner := HexCoordinates.center_of(raised) + offset
		corners[Vector2i(roundi(corner.x * 1000.0), roundi(corner.z * 1000.0))] = true
	var checked := 0
	for post in board.mooring_node().posts():
		var at := post.global_position
		if corners.has(Vector2i(roundi(at.x * 1000.0), roundi(at.z * 1000.0))):
			var post_top := at.y + (post.mesh as CylinderMesh).height / 2.0
			assert_almost_eq(post_top, top - PierSpace.DECK_THICKNESS, 0.001)
			checked += 1
	assert_gt(checked, 0)
