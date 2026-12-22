extends GutTest


func _tiles(count: int) -> Array[Tile]:
	var tiles: Array[Tile] = []
	for i in count:
		tiles.append(ParadeTestTiles.tile([Domain.Kind.FOREST]))
	return tiles


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_it_copies_what_it_is_given() -> void:
	var tiles := _tiles(3)
	var pile := DrawPile.new(tiles)
	pile.draw(2, _rng(1))
	assert_eq(tiles.size(), 3)
	assert_eq(pile.size(), 1)


func test_it_draws_what_it_has_and_takes_tiles_back() -> void:
	var tiles := _tiles(2)
	var pile := DrawPile.new(tiles)
	var drawn := pile.draw(3, _rng(1))
	assert_eq(drawn.size(), 2)
	assert_eq(pile.draw(3, _rng(1)), [] as Array[Tile])
	pile.put_back(drawn)
	assert_eq(pile.size(), 2)


func test_the_same_seed_draws_the_same() -> void:
	var tiles := _tiles(8)
	assert_eq(DrawPile.new(tiles).draw(3, _rng(4)), DrawPile.new(tiles).draw(3, _rng(4)))
