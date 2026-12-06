extends GutTest


func _where(reach: TileWhere.Reach, steps := 2) -> TileWhere:
	var where := TileWhere.new()
	where.reach = reach
	where.steps = steps
	return where


func _whose(owner: TileWhose.Owner, kinship: TileWhose.Kinship) -> TileWhose:
	var whose := TileWhose.new()
	whose.owner = owner
	whose.kinship = kinship
	return whose


func test_an_adjacent_own_tile_reads_with_its_place_first() -> void:
	assert_eq(
		TilePhrase.subject(
			_where(TileWhere.Reach.ADJACENT),
			_whose(TileWhose.Owner.OWN, TileWhose.Kinship.ANY),
			false
		),
		"adjacent own tile"
	)


func test_a_kinship_phrase_agrees_with_number() -> void:
	var anywhere := _where(TileWhere.Reach.ANYWHERE)
	assert_eq(
		TilePhrase.subject(anywhere, _whose(TileWhose.Owner.ANY, TileWhose.Kinship.SHARES), true),
		"tiles that share its domain"
	)
	assert_eq(
		TilePhrase.subject(
			anywhere, _whose(TileWhose.Owner.RIVAL, TileWhose.Kinship.DIFFERS), false
		),
		"rival tile whose domain differs"
	)


func test_reach_and_place_differ_only_for_adjacent() -> void:
	assert_eq(TilePhrase.reach(_where(TileWhere.Reach.WITHIN, 2)), " within 2 steps")
	assert_eq(TilePhrase.reach(_where(TileWhere.Reach.ADJACENT)), "")
	assert_eq(TilePhrase.place(_where(TileWhere.Reach.ADJACENT)), " adjacent")
	assert_eq(TilePhrase.place(_where(TileWhere.Reach.ANYWHERE)), " anywhere")


func test_the_article_follows_the_first_letter() -> void:
	assert_eq(TilePhrase.with_article("own tile"), "an own tile")
	assert_eq(TilePhrase.with_article("rival tile"), "a rival tile")


func test_a_tally_reads_once_for_each() -> void:
	var tally := TileTally.new()
	tally.where = _where(TileWhere.Reach.WITHIN, 2)
	tally.whose = _whose(TileWhose.Owner.OWN, TileWhose.Kinship.ANY)
	assert_eq(TilePhrase.tally(tally), " once for each own tile within 2 steps")
	assert_eq(TilePhrase.tally(null), "")
