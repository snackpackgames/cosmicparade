extends GutTest


func _tally(reach: TileWhere.Reach, owner: TileWhose.Owner) -> TileTally:
	var tally := TileTally.new()
	tally.where = TileWhere.new()
	tally.where.reach = reach
	tally.whose = TileWhose.new()
	tally.whose.owner = owner
	return tally


func _effect(
	script: GDScript,
	reach: TileWhere.Reach,
	owner: TileWhose.Owner,
	kinship: TileWhose.Kinship,
	tally: TileTally = null
) -> TileEffect:
	var effect: TileEffect = script.new()
	effect.where = TileWhere.new()
	effect.where.reach = reach
	effect.whose = TileWhose.new()
	effect.whose.owner = owner
	effect.whose.kinship = kinship
	effect.for_each = tally
	return effect


func test_flip_reads_each_matching_tile() -> void:
	var effect := _effect(
		FlipAction, TileWhere.Reach.ADJACENT, TileWhose.Owner.RIVAL, TileWhose.Kinship.DIFFERS
	)
	assert_eq(effect.describe(), "Flip each adjacent rival tile whose domain differs.")


func test_root_this_tile_with_a_tally() -> void:
	var effect := _effect(
		RootAction,
		TileWhere.Reach.THIS_TILE,
		TileWhose.Owner.ANY,
		TileWhose.Kinship.ANY,
		_tally(TileWhere.Reach.ADJACENT, TileWhose.Owner.OWN)
	)
	assert_eq(effect.describe(), "Root this tile once for each adjacent own tile.")


func test_project_names_where_the_influence_goes() -> void:
	assert_eq(
		(
			_effect(
				ProjectAction, TileWhere.Reach.ADJACENT, TileWhose.Owner.ANY, TileWhose.Kinship.ANY
			)
			. describe()
		),
		"Project this tile's domain influence onto adjacent tiles."
	)
	assert_eq(
		(
			_effect(
				ProjectAction, TileWhere.Reach.WITHIN, TileWhose.Owner.ANY, TileWhose.Kinship.ANY
			)
			. describe()
		),
		"Project this tile's domain influence within 2 steps."
	)


func test_manifest_names_its_spirit() -> void:
	var effect := _effect(
		ManifestAction, TileWhere.Reach.THIS_TILE, TileWhose.Owner.ANY, TileWhose.Kinship.ANY
	)
	assert_eq(effect.describe("Moss Warden"), "Manifest the Moss Warden's presence.")
	assert_eq(effect.describe(), "Manifest the spirit's presence.")
	assert_true(effect.lustre_only())


func test_bless_is_lustre_only_and_flip_is_not() -> void:
	assert_true(BlessAction.new().lustre_only())
	assert_eq(BlessAction.new().describe(), "Leave a blessing here when this tile returns.")
	assert_false(FlipAction.new().lustre_only())


func test_a_projection_that_names_an_owner_is_invalid() -> void:
	assert_false(
		(
			_effect(
				ProjectAction,
				TileWhere.Reach.ADJACENT,
				TileWhose.Owner.RIVAL,
				TileWhose.Kinship.ANY
			)
			. is_valid()
		)
	)
	assert_true(
		(
			_effect(
				ProjectAction, TileWhere.Reach.ADJACENT, TileWhose.Owner.ANY, TileWhose.Kinship.ANY
			)
			. is_valid()
		)
	)


func test_an_effect_without_parts_is_invalid() -> void:
	assert_false(FlipAction.new().is_valid())


func test_each_action_names_its_glyph() -> void:
	assert_eq(FlipAction.new().glyph_name(), &"flip")
	assert_eq(ProjectAction.new().glyph_name(), &"project")
	assert_eq(RootAction.new().glyph_name(), &"root")
	assert_eq(BlessAction.new().glyph_name(), &"bless")
	assert_eq(ManifestAction.new().glyph_name(), &"manifest")
