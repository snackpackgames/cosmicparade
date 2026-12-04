extends GutTest
## The authored placeholder roster matches its specification.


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


func _specified() -> TerrainFeatureTable:
	var size := RegionSizeCondition.new()
	size.minimum = 3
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
						DropCondition.new(),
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


func _stool(hex: Vector2i) -> InfluenceZone:
	return InfluenceZone.project(Domain.Kind.FOREST, [hex] as Array[Vector2i], 1)


func _site_rows(sites: Array[FeatureSite]) -> Array:
	var rows: Array = []
	for site in sites:
		rows.append([site.key, site.feature.feature_name, site.facing])
	rows.sort()
	return rows


func test_the_board_table_orders_grove_then_fall_then_rim() -> void:
	var table: TerrainFeatureTable = load(TerrainFeatureTable.BOARD_PATH)
	var names: Array[String] = []
	for feature in table.features:
		names.append(feature.feature_name)
	assert_eq(names, ["grove_placeholder", "fall_placeholder", "rim_placeholder"] as Array[String])


func test_fall_spans_a_drop_and_the_others_do_not() -> void:
	var table: TerrainFeatureTable = load(TerrainFeatureTable.BOARD_PATH)
	assert_eq(
		[table.features[0].spans_drop, table.features[1].spans_drop, table.features[2].spans_drop],
		[false, true, false]
	)


func test_the_authored_table_grows_the_same_sites_as_the_specification() -> void:
	var board := HexCoordinates.disc(Vector2i.ZERO, 3)
	var effects: InfluenceEffectTable = load(InfluenceEffectTable.BOARD_PATH)
	var zones: Array[InfluenceZone] = [
		InfluenceZone.project(Domain.Kind.STONE, [Vector2i(3, 0)] as Array[Vector2i], 2),
		_stool(Vector2i(-1, 0)),
		_stool(Vector2i(-2, 1)),
		_stool(Vector2i(-1, 1)),
	]
	var authored := TerrainDerivation.sites(
		board, zones, effects, load(TerrainFeatureTable.BOARD_PATH)
	)
	var specified := TerrainDerivation.sites(board, zones, effects, _specified())
	assert_false(authored.is_empty())
	assert_eq(_site_rows(authored), _site_rows(specified))
