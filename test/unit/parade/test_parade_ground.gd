extends GutTest


func _ground() -> ParadeGround:
	return load(ParadeGround.FIRST_PATH)


func test_the_first_ground_blights_its_outer_ring() -> void:
	var ground := _ground()
	var expected := ParadeLattice.in_order(HexCoordinates.ring(Vector2i.ZERO, 3))
	assert_eq(ParadeLattice.in_order(ground.starting_blight), expected)


func test_the_first_ground_holds_the_placeholder_numbers() -> void:
	var ground := _ground()
	assert_eq(ground.radius, 3)
	assert_eq(ground.spread, 2)
	assert_eq(ground.round_limit, 10)
	assert_eq(ground.cleanse_target, 75)
	assert_false(ground.ground_name.is_empty())


func test_each_board_is_new_and_starts_blighted() -> void:
	var ground := _ground()
	var board := ground.board()
	assert_ne(board, ground.board())
	assert_eq(board.hexes.size(), 37)
	for hex in ground.starting_blight:
		assert_true(board.is_blighted(hex))
	assert_false(board.is_blighted(Vector2i.ZERO))


func test_the_first_ground_lists_every_demand_objective_and_tier() -> void:
	var ground := _ground()
	assert_eq(ground.demand_pool.size(), 6)
	assert_eq(ground.objective_pool.size(), 4)
	var tiers := ground.reward_tiers.map(func(tier: RewardTier) -> String: return tier.tier_name)
	assert_eq(tiers, ["Bronze", "Silver", "Gold"])
	for demand in ground.demand_pool:
		assert_not_null(demand.structure)
