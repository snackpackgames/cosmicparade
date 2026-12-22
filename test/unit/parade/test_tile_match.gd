extends GutTest

const REACH := TileWhere.Reach
const FOREST := Domain.Kind.FOREST
const FLAME := Domain.Kind.FLAME

var board: ParadeBoard


func before_each() -> void:
	board = ParadeBoard.new(3, [] as Array[Vector2i])


func _put(domains: Array, hex: Vector2i) -> PlacedTile:
	var placed := PlacedTile.create(ParadeTestTiles.tile(domains), hex)
	board.put(placed)
	return placed


func _matches(
	subject: PlacedTile,
	other: PlacedTile,
	reach: TileWhere.Reach,
	whose := ParadeTestTiles.whose(),
	boosted := false,
	steps := 2,
) -> bool:
	return TileMatch.is_match(subject, other, ParadeTestTiles.place(reach, steps), whose, boosted)


func test_only_this_tile_means_itself() -> void:
	var subject := _put([FOREST], Vector2i.ZERO)
	assert_true(_matches(subject, subject, REACH.THIS_TILE))
	assert_false(_matches(subject, subject, REACH.ADJACENT))
	assert_false(_matches(subject, subject, REACH.WITHIN))
	assert_false(_matches(subject, subject, REACH.ANYWHERE))


func test_a_boost_reaches_one_step_further() -> void:
	var subject := _put([FOREST], Vector2i.ZERO)
	var near := _put([FOREST], Vector2i(1, 0))
	var far := _put([FOREST], Vector2i(2, 0))
	var whose := ParadeTestTiles.whose()
	assert_true(_matches(subject, subject, REACH.THIS_TILE, whose, true))
	assert_true(_matches(subject, near, REACH.THIS_TILE, whose, true))
	assert_false(_matches(subject, far, REACH.THIS_TILE, whose, true))
	assert_true(_matches(subject, far, REACH.ADJACENT, whose, true))
	assert_false(_matches(subject, subject, REACH.ADJACENT, whose, true))


func test_steps_of_each_reach() -> void:
	assert_eq(TileMatch.steps_of(ParadeTestTiles.place(REACH.THIS_TILE)), 0)
	assert_eq(TileMatch.steps_of(ParadeTestTiles.place(REACH.ADJACENT)), 1)
	assert_eq(TileMatch.steps_of(ParadeTestTiles.place(REACH.WITHIN, 3)), 3)
	assert_eq(TileMatch.steps_of(ParadeTestTiles.place(REACH.ANYWHERE)), TileMatch.EVERYWHERE)
	assert_eq(TileMatch.steps_of(ParadeTestTiles.place(REACH.WITHIN, 3), true), 4)


func test_rival_matches_nothing_and_own_matches_every_tile() -> void:
	var subject := _put([FOREST], Vector2i.ZERO)
	_put([FOREST], Vector2i(1, 0))
	_put([FLAME], Vector2i(-1, 0))
	var anywhere := ParadeTestTiles.place(REACH.ANYWHERE)
	var rival := ParadeTestTiles.whose(TileWhose.Owner.RIVAL)
	var own := ParadeTestTiles.whose(TileWhose.Owner.OWN)
	assert_eq(TileMatch.matching(board, subject, anywhere, rival), [])
	var hexes := TileMatch.matching(board, subject, anywhere, own).map(
		func(placed: PlacedTile) -> Vector2i: return placed.hex
	)
	assert_eq(hexes, [Vector2i(-1, 0), Vector2i(1, 0)])


func test_kinship_reads_clay_domains() -> void:
	var subject := _put([FOREST], Vector2i.ZERO)
	var both := _put([FOREST, FLAME], Vector2i(1, 0))
	var flame := _put([FLAME], Vector2i(-1, 0))
	_put([FOREST], Vector2i(-1, 1)).projection_steps = 1
	assert_eq(board.domains_on(flame.hex), [0, 4])
	var shares := ParadeTestTiles.whose(TileWhose.Owner.ANY, TileWhose.Kinship.SHARES)
	var differs := ParadeTestTiles.whose(TileWhose.Owner.ANY, TileWhose.Kinship.DIFFERS)
	assert_true(_matches(subject, both, REACH.ADJACENT, shares))
	assert_false(_matches(subject, both, REACH.ADJACENT, differs))
	assert_true(_matches(subject, flame, REACH.ADJACENT, differs))
	assert_false(_matches(subject, flame, REACH.ADJACENT, shares))


func test_a_guard_has_charges_only_for_matching_targets() -> void:
	var rooter := _put([FOREST], Vector2i.ZERO)
	var near := _put([FOREST], Vector2i(1, 0))
	var far := _put([FOREST], Vector2i(3, 0))
	var guard := RootGuard.create(
		ParadeTestTiles.place(REACH.ADJACENT), ParadeTestTiles.whose(), false, 2
	)
	assert_eq(guard.left_for(rooter, near), 2)
	assert_eq(guard.left_for(rooter, far), 0)
	guard.spent[near] = 1
	assert_eq(guard.left_for(rooter, near), 1)
