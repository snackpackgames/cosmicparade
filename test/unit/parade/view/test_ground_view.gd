extends GutTest
## The parade ground on screen: one node per space, each drawing only itself (adr/0019).

const GROUND_VIEW := preload("res://parade/view/ground_view.tscn")
const KIND := PageantEvent.Kind
const SQUARE: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0)]

var _board: ParadeBoard
var _view: GroundView


func before_each() -> void:
	_board = ParadeBoard.new(3, [Vector2i(-3, 0)] as Array[Vector2i])
	_view = autofree(GROUND_VIEW.instantiate())
	add_child(_view)
	_view.build(_board)


func _children_of_type(type: Variant) -> Array[Node]:
	var found: Array[Node] = []
	for child in _view.find_children("*", "", true, false):
		if is_instance_of(child, type):
			found.append(child)
	return found


func _put(hex: Vector2i, domains := [0]) -> PlacedTile:
	var placed := PlacedTile.create(ParadeTestTiles.tile(domains), hex)
	_board.put(placed)
	return placed


func test_build_makes_a_space_for_every_hex_and_shape() -> void:
	assert_eq(_children_of_type(ParadeSpace).size(), 37)
	assert_eq(_children_of_type(FusionSpace).size(), 144)


func test_every_hex_space_is_pickable_on_parade_space_alone() -> void:
	for hex in _board.hexes:
		var space := _view.space_at(hex)
		assert_eq(space.collision_layer, 1 << 24, "layer of %s" % hex)
		assert_eq(space.collision_mask, 0, "mask of %s" % hex)
		assert_eq(space.hex, hex)
		assert_almost_eq(space.position, ParadeLattice.center_of(hex), Vector3.ONE * 0.0001)


func test_a_put_tile_appears_on_sync_and_goes_on_remove() -> void:
	var placed := _put(Vector2i(1, 0))
	_view.sync([] as Array[Vector2i])
	assert_not_null(_view.tile_node(Vector2i(1, 0)))
	_board.remove(placed)
	_view.sync([] as Array[Vector2i])
	assert_null(_view.tile_node(Vector2i(1, 0)))


func test_a_burgeoning_square_is_lit_and_an_empty_one_is_not() -> void:
	_put(Vector2i(0, 0))
	_put(Vector2i(1, 0))
	_view.sync([] as Array[Vector2i])
	assert_true(_view.fusion_node(ParadeShape.create(SQUARE)).lit)
	var empty := ParadeShape.create([Vector2i(-1, 0), Vector2i(-2, 0)] as Array[Vector2i])
	assert_false(_view.fusion_node(empty).lit)


func test_sync_shows_the_blight_and_its_next_step() -> void:
	_view.sync([Vector2i(-2, 0)] as Array[Vector2i])
	assert_true(_view.space_at(Vector2i(-3, 0)).blighted)
	assert_true(_view.space_at(Vector2i(-2, 0)).next)
	assert_false(_view.space_at(Vector2i(0, 0)).next)


func test_a_preview_marks_its_shapes_and_cleansed_hexes_until_cleared() -> void:
	var preview := PlacementPreview.new()
	preview.shapes.append(ParadeShape.create(SQUARE))
	preview.cleansed.append(Vector2i(-3, 0))
	_view.show_preview(preview)
	assert_true(_view.fusion_node(ParadeShape.create(SQUARE)).previewed)
	assert_true(_view.space_at(Vector2i(-3, 0)).previewed)
	_view.show_preview(null)
	assert_false(_view.fusion_node(ParadeShape.create(SQUARE)).previewed)
	assert_false(_view.space_at(Vector2i(-3, 0)).previewed)


func test_refused_hexes_are_marked_until_replaced() -> void:
	_view.mark_refused([Vector2i(2, 0)] as Array[Vector2i])
	assert_true(_view.space_at(Vector2i(2, 0)).refused)
	_view.mark_refused([] as Array[Vector2i])
	assert_false(_view.space_at(Vector2i(2, 0)).refused)


func test_playing_placed_shows_the_tile_before_any_sync() -> void:
	var placed := _put(Vector2i(1, 0))
	var event := PageantEvent.of(KIND.PLACED, placed.hex)
	event.placed = placed
	_view.play_event(event, 0.0)
	assert_not_null(_view.tile_node(Vector2i(1, 0)))


func test_playing_blighted_and_cleansed_turn_one_space() -> void:
	_view.play_event(PageantEvent.of(KIND.BLIGHTED, Vector2i(0, 0)), 0.0)
	assert_true(_view.space_at(Vector2i(0, 0)).blighted)
	_view.play_event(PageantEvent.of(KIND.CLEANSED, Vector2i(0, 0)), 0.0)
	assert_false(_view.space_at(Vector2i(0, 0)).blighted)


func test_playing_a_formed_overlap_lights_its_shape() -> void:
	_put(Vector2i(0, 0))
	_put(Vector2i(1, 0))
	var event := PageantEvent.of(KIND.BURGEON_FORMED, Vector2i(0, 0))
	event.shape = ParadeShape.create(SQUARE)
	_view.play_event(event, 0.0)
	assert_true(_view.fusion_node(event.shape).lit)


func test_playing_blessed_shows_the_blessing() -> void:
	_view.play_event(PageantEvent.of(KIND.BLESSED, Vector2i(2, 0)), 0.0)
	assert_true(_view.space_at(Vector2i(2, 0)).blessed)


func test_playing_flipped_turns_the_tile_over() -> void:
	var placed := _put(Vector2i(1, 0))
	_view.sync([] as Array[Vector2i])
	var event := PageantEvent.of(KIND.FLIPPED, placed.hex)
	event.placed = placed
	event.front_up = false
	_view.play_event(event, 0.0)
	await wait_process_frames(2)
	assert_false(_view.tile_node(Vector2i(1, 0)).is_front_up())


func test_playing_returned_takes_the_tile_away() -> void:
	var placed := _put(Vector2i(1, 0))
	_view.sync([] as Array[Vector2i])
	var event := PageantEvent.of(KIND.RETURNED, placed.hex)
	event.placed = placed
	_view.play_event(event, 0.0)
	assert_null(_view.tile_node(Vector2i(1, 0)))


func test_playing_paid_raises_a_label() -> void:
	var event := PageantEvent.of(KIND.PAID, Vector2i(0, 0))
	event.shape = ParadeShape.create(SQUARE)
	event.text = "Meld"
	event.amount = 2
	_view.play_event(event, 0.5)
	var labels := _children_of_type(Label3D)
	assert_eq(labels.size(), 1)
	assert_eq((labels[0] as Label3D).text, "+2 Meld")


func test_every_slab_face_is_wound_so_it_is_not_culled() -> void:
	var mesh := SlabMesh.of(ParadeLattice.corners_of(ParadeShape.create(SQUARE)), 0.2)
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	assert_gt(vertices.size(), 0)
	for triangle in range(0, vertices.size(), 3):
		var right_hand := (
			(vertices[triangle + 1] - vertices[triangle])
			. cross(vertices[triangle + 2] - vertices[triangle])
			. normalized()
		)
		assert_lt(right_hand.dot(normals[triangle]), 0.0, "triangle %d" % [triangle / 3])


# The PlacedTile already holds the cascade's end state; the beat shows the face it landed on.
func test_playing_placed_shows_the_face_it_landed_on() -> void:
	var placed := _put(Vector2i(1, 0))
	placed.front_up = false
	var event := PageantEvent.of(KIND.PLACED, placed.hex)
	event.placed = placed
	event.front_up = true
	_view.play_event(event, 0.0)
	assert_true(_view.tile_node(Vector2i(1, 0)).is_front_up())
