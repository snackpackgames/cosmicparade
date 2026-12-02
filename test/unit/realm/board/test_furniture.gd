extends GutTest
## The authored furniture resource and the placeholder pieces in data/realm/furniture.


func _authored() -> Array[Furniture]:
	var pieces: Array[Furniture] = []
	for file: String in DirAccess.get_files_at("res://data/realm/furniture"):
		pieces.append(load("res://data/realm/furniture/%s" % file.trim_suffix(".remap")))
	return pieces


func test_every_authored_piece_is_loadable_and_has_a_name_and_a_shape() -> void:
	for piece in _authored():
		assert_false(piece.piece_name.is_empty(), piece.resource_path)
		assert_not_null(piece.carriable, "%s is carriable" % piece.resource_path)
		assert_true(piece.projection.reach >= 0, piece.resource_path)
		assert_true(
			Footprint.offsets_for(piece.carriable.shape).has(piece.carriable.anchor),
			"%s anchor" % piece.resource_path
		)


# The authored values, carried over from the fields they replaced.
func test_the_authored_pieces_keep_their_shapes_criteria_and_projections() -> void:
	var stool: Furniture = load("res://data/realm/furniture/mushroom_stool.tres")
	assert_eq(stool.carriable.shape, Footprint.Shape.SINGLE)
	assert_eq(stool.carriable.criteria.size(), 0)
	assert_eq(stool.projection.domain, Domain.Kind.FOREST)
	assert_eq(stool.projection.reach, 1)
	var bench: Furniture = load("res://data/realm/furniture/fern_bench.tres")
	assert_eq(bench.carriable.shape, Footprint.Shape.STRAIGHT)
	assert_eq(bench.carriable.anchor, Vector2i(1, 0))
	assert_eq(bench.carriable.criteria.size(), 2)
	assert_true(bench.carriable.criteria[0] is DomainInfluenceCriterion)
	assert_true(bench.carriable.criteria[1] is LevelFootprintCriterion)
	assert_eq(bench.projection.domain, Domain.Kind.FOREST)
	assert_eq(bench.projection.reach, 1)
	var stone: Furniture = load("res://data/realm/furniture/standing_stone.tres")
	assert_eq(stone.carriable.shape, Footprint.Shape.SINGLE)
	assert_true(stone.carriable.criteria[0] is BoardPositionCriterion)
	assert_eq(stone.projection.domain, Domain.Kind.STONE)
	assert_eq(stone.projection.reach, 2)


func test_furniture_projects_a_fixed_domain_and_holds_no_offering() -> void:
	for piece in _authored():
		assert_false(piece.projection.from_vessel, piece.resource_path)
		assert_null(piece.vessel, piece.resource_path)
		assert_null(piece.reading, piece.resource_path)


func test_reach_defaults_to_one() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/52 — radius 1 is the
	# baseline, authored per piece.
	assert_eq(InfluenceProjectionSpec.new().reach, 1)


func test_no_authored_piece_requires_one_zone_of_its_own_domain() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/55 — "domain X >= 1"
	# where X is the piece's own domain is always true, because the piece's own
	# zone covers all of its own hexes. Harmless, but a no-op.
	for piece in _authored():
		for criterion: PlacementCriterion in piece.carriable.criteria:
			if criterion is DomainInfluenceCriterion:
				var influence := criterion as DomainInfluenceCriterion
				assert_false(
					influence.domain == piece.projection.domain and influence.minimum <= 1,
					"%s authors a no-op criterion" % piece.resource_path
				)
