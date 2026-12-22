extends GutTest

const KIND := PageantEvent.Kind
const FOREST := Domain.Kind.FOREST
const FLAME := Domain.Kind.FLAME

var board: ParadeBoard


func before_each() -> void:
	board = ParadeBoard.new(3, [] as Array[Vector2i])


func _structure(kind: Structure.Kind, size := 4) -> Structure:
	var structure := Structure.new()
	structure.kind = kind
	structure.size = size
	return structure


func _put(hex: Vector2i, domains := [FOREST]) -> PlacedTile:
	var placed := PlacedTile.create(ParadeTestTiles.tile(domains), hex)
	board.put(placed)
	return placed


func _shape(triangle: bool) -> ParadeShape:
	for shape in board.shapes:
		if shape.is_triangle() == triangle:
			return shape
	return null


func _shape_event(kind: PageantEvent.Kind, triangle: bool) -> PageantEvent:
	var event := PageantEvent.of(kind)
	event.shape = _shape(triangle)
	return event


func _placed_event(hex: Vector2i) -> PageantEvent:
	var event := PageantEvent.of(KIND.PLACED, hex)
	event.placed = _put(hex)
	return event


func _flipped_event(by_effect: bool) -> PageantEvent:
	var event := PageantEvent.of(KIND.FLIPPED)
	event.by_effect = by_effect
	return event


func test_a_meld_is_a_square_melding() -> void:
	var meld := _structure(Structure.Kind.MELD)
	assert_true(meld.is_formed_by(_shape_event(KIND.MELD_FORMED, false), board))
	assert_false(meld.is_formed_by(_shape_event(KIND.MELD_FORMED, true), board))
	assert_false(meld.is_formed_by(_shape_event(KIND.BURGEON_FORMED, false), board))


func test_a_burgeon_is_a_square_burgeoning() -> void:
	var burgeon := _structure(Structure.Kind.BURGEON)
	assert_true(burgeon.is_formed_by(_shape_event(KIND.BURGEON_FORMED, false), board))
	assert_false(burgeon.is_formed_by(_shape_event(KIND.BURGEON_FORMED, true), board))


func test_a_meld_of_three_is_a_triangle_across_three_domains() -> void:
	var meld_of_three := _structure(Structure.Kind.MELD_OF_THREE)
	assert_true(meld_of_three.is_formed_by(_shape_event(KIND.MELD_OF_THREE_FORMED, true), board))
	assert_false(meld_of_three.is_formed_by(_shape_event(KIND.MELD_FORMED, true), board))


func test_a_burgeon_stack_is_a_triangle_burgeoning() -> void:
	var stack := _structure(Structure.Kind.BURGEON_STACK)
	assert_true(stack.is_formed_by(_shape_event(KIND.BURGEON_FORMED, true), board))
	assert_false(stack.is_formed_by(_shape_event(KIND.BURGEON_FORMED, false), board))


func test_a_chain_forms_when_a_placement_first_reaches_its_size() -> void:
	var chain := _structure(Structure.Kind.CHAIN, 4)
	_put(Vector2i(-1, 0))
	_put(Vector2i(0, 0))
	assert_false(chain.is_formed_by(_placed_event(Vector2i(1, 0)), board))
	assert_true(chain.is_formed_by(_placed_event(Vector2i(2, 0)), board))
	assert_false(chain.is_formed_by(_placed_event(Vector2i(3, 0)), board))


func test_joining_two_short_groups_forms_a_chain() -> void:
	var chain := _structure(Structure.Kind.CHAIN, 4)
	_put(Vector2i(-2, 0))
	_put(Vector2i(-1, 0))
	_put(Vector2i(1, 0))
	_put(Vector2i(2, 0))
	assert_true(chain.is_formed_by(_placed_event(Vector2i.ZERO), board))


func test_a_cascade_is_a_flip_by_another_tile_s_effect() -> void:
	var cascade := _structure(Structure.Kind.CASCADE)
	assert_true(cascade.is_formed_by(_flipped_event(true), board))
	assert_false(cascade.is_formed_by(_flipped_event(false), board))
	assert_eq(cascade.standing(board), 0)


func test_standing_counts_what_is_on_the_board() -> void:
	_put(Vector2i(0, 0))
	_put(Vector2i(1, 0))
	_put(Vector2i(0, 1))
	assert_eq(_structure(Structure.Kind.BURGEON_STACK).standing(board), 1)
	assert_eq(_structure(Structure.Kind.BURGEON).standing(board), 3)
	assert_eq(_structure(Structure.Kind.MELD).standing(board), 0)
	_put(Vector2i(-3, 0))
	_put(Vector2i(-3, 1))
	_put(Vector2i(-3, 2))
	_put(Vector2i(-3, 3))
	assert_eq(_structure(Structure.Kind.CHAIN, 3).standing(board), 2)
	assert_eq(_structure(Structure.Kind.CHAIN, 4).standing(board), 1)


func test_standing_melds_of_three() -> void:
	_put(Vector2i(0, 0), [FOREST])
	_put(Vector2i(1, 0), [FLAME])
	_put(Vector2i(0, 1), [Domain.Kind.STONE])
	assert_eq(_structure(Structure.Kind.MELD_OF_THREE).standing(board), 1)


func test_each_structure_describes_itself() -> void:
	var names := {
		Structure.Kind.MELD: "Meld",
		Structure.Kind.BURGEON: "Burgeon",
		Structure.Kind.MELD_OF_THREE: "Meld of three",
		Structure.Kind.BURGEON_STACK: "Burgeon stack of three",
		Structure.Kind.CHAIN: "Chain of 4",
		Structure.Kind.CASCADE: "Cascade",
	}
	for kind in names:
		assert_eq(_structure(kind).describe(), names[kind])
