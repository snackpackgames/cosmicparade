extends GutTest
## Biome ground and feature sites, against the placeholder roster's fixtures.

var board: Array[Vector2i]
var effects: InfluenceEffectTable
var features: TerrainFeatureTable


func before_all() -> void:
	board = HexCoordinates.disc(Vector2i.ZERO, 3)
	effects = load(InfluenceEffectTable.BOARD_PATH)
	features = _placeholders()


func _stool(hex: Vector2i) -> InfluenceZone:
	return InfluenceZone.project(Domain.Kind.FOREST, [hex] as Array[Vector2i], 1)


func _stone(hex: Vector2i) -> InfluenceZone:
	return InfluenceZone.project(Domain.Kind.STONE, [hex] as Array[Vector2i], 2)


func _count(side: DomainCountCondition.Side, domain: Domain.Kind) -> DomainCountCondition:
	var condition := DomainCountCondition.new()
	condition.side = side
	condition.domain = domain
	return condition


func _feature(feature_name: String, conditions: Array[SpawnCondition]) -> TerrainFeature:
	var feature := TerrainFeature.new()
	feature.feature_name = feature_name
	feature.conditions = conditions
	return feature


func _placeholders() -> TerrainFeatureTable:
	var size := RegionSizeCondition.new()
	size.minimum = 3
	var drop := DropCondition.new()
	var table := TerrainFeatureTable.new()
	table.features = (
		[
			_feature(
				"grove_placeholder",
				(
					[
						_count(DomainCountCondition.Side.INSIDE, Domain.Kind.FOREST),
						_count(DomainCountCondition.Side.OUTSIDE, Domain.Kind.STONE),
						size,
					]
					as Array[SpawnCondition]
				)
			),
			_feature(
				"fall_placeholder",
				(
					[
						_count(DomainCountCondition.Side.INSIDE, Domain.Kind.FOREST),
						drop,
					]
					as Array[SpawnCondition]
				)
			),
			_feature(
				"rim_placeholder",
				(
					[
						_count(DomainCountCondition.Side.INSIDE, Domain.Kind.STONE),
						VoidCondition.new(),
					]
					as Array[SpawnCondition]
				)
			),
		]
		as Array[TerrainFeature]
	)
	return table


func _key(a: Vector2i, b: Vector2i) -> Vector4i:
	var first := a
	var second := b
	if b.x < a.x or (b.x == a.x and b.y < a.y):
		first = b
		second = a
	return Vector4i(first.x, first.y, second.x, second.y)


func _site_between(sites: Array[FeatureSite], a: Vector2i, b: Vector2i) -> FeatureSite:
	for site in sites:
		if site.key == _key(a, b):
			return site
	fail_test("no site between %s and %s" % [a, b])
	return FeatureSite.new()


func _grove_zones() -> Array[InfluenceZone]:
	return (
		[
			_stone(Vector2i(3, 0)),
			_stool(Vector2i(-1, 0)),
			_stool(Vector2i(-2, 1)),
			_stool(Vector2i(-1, 1))
		]
		as Array[InfluenceZone]
	)


func test_a_lone_stool_grows_one_biome_hex() -> void:
	var ground := TerrainDerivation.biome_ground(
		board, [_stool(Vector2i(-1, 0))] as Array[InfluenceZone], effects
	)
	assert_eq(ground.keys(), [Vector2i(-1, 0)])


func test_overlapping_stools_grow_a_fall_down_the_raised_edge() -> void:
	var zones: Array[InfluenceZone] = [_stool(Vector2i(0, 0)), _stool(Vector2i(1, 0))]
	var sites := TerrainDerivation.sites(board, zones, effects, features)
	var site := _site_between(sites, Vector2i(1, -1), Vector2i(1, -2))
	assert_eq(site.feature.feature_name, "fall_placeholder")
	assert_eq(site.facing, Vector2i(1, -1))
	assert_eq(site.drop, 1)


func test_a_standing_stone_on_the_rim_grows_rim_features_facing_the_void() -> void:
	var sites := TerrainDerivation.sites(
		board, [_stone(Vector2i(3, 0))] as Array[InfluenceZone], effects, features
	)
	var site := _site_between(sites, Vector2i(3, 0), Vector2i(4, 0))
	assert_eq(site.feature.feature_name, "rim_placeholder")
	assert_eq(site.facing, Vector2i(3, 0))


func test_grove_wins_where_grove_and_fall_both_qualify() -> void:
	var sites := TerrainDerivation.sites(board, _grove_zones(), effects, features)
	assert_eq(
		_site_between(sites, Vector2i(0, 1), Vector2i(1, 1)).feature.feature_name,
		"grove_placeholder"
	)
	var contested := _site_between(sites, Vector2i(0, 0), Vector2i(1, 0))
	assert_eq(contested.feature.feature_name, "grove_placeholder")
	assert_eq(contested.facing, Vector2i(0, 0))


func test_a_seam_between_two_regions_holds_one_feature() -> void:
	var keys := {}
	for site in TerrainDerivation.sites(board, _grove_zones(), effects, features):
		assert_false(keys.has(site.key), "one site per seam")
		keys[site.key] = true


func test_a_two_sided_tie_at_equal_depth_faces_out_of_the_smaller_hex() -> void:
	var table := TerrainFeatureTable.new()
	table.features = [_feature("any", [] as Array[SpawnCondition])] as Array[TerrainFeature]
	var zones: Array[InfluenceZone] = [
		InfluenceZone.project(Domain.Kind.FOREST, [Vector2i(-1, 0)] as Array[Vector2i], 0),
		InfluenceZone.project(Domain.Kind.STONE, [Vector2i(0, 0)] as Array[Vector2i], 0),
	]
	var site := _site_between(
		TerrainDerivation.sites(board, zones, effects, table), Vector2i(-1, 0), Vector2i(0, 0)
	)
	assert_eq(site.facing, Vector2i(-1, 0))


func test_seams_from_an_uncovered_hex_is_empty() -> void:
	assert_true(
		(
			TerrainDerivation
			. seams_from(Vector2i.ZERO, board, [] as Array[InfluenceZone], effects)
			. is_empty()
		)
	)


func test_an_empty_board_grows_nothing() -> void:
	assert_true(
		TerrainDerivation.sites(board, [] as Array[InfluenceZone], effects, features).is_empty()
	)
	assert_true(
		TerrainDerivation.biome_ground(board, [] as Array[InfluenceZone], effects).is_empty()
	)
