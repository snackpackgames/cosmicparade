extends GutTest


func _trigger(
	script: GDScript,
	reach: TileWhere.Reach,
	owner: TileWhose.Owner,
	kinship := TileWhose.Kinship.ANY
) -> TileTrigger:
	var trigger: TileTrigger = script.new()
	trigger.where = TileWhere.new()
	trigger.where.reach = reach
	trigger.whose = TileWhose.new()
	trigger.whose.owner = owner
	trigger.whose.kinship = kinship
	return trigger


func test_placed_reads_with_the_place_before_the_owner() -> void:
	assert_eq(
		_trigger(PlacedTrigger, TileWhere.Reach.ADJACENT, TileWhose.Owner.RIVAL).describe(),
		"Flips when an adjacent rival tile is placed."
	)


func test_flips_puts_a_distance_after_the_verb() -> void:
	assert_eq(
		_trigger(FlipsTrigger, TileWhere.Reach.WITHIN, TileWhose.Owner.RIVAL).describe(),
		"Flips when a rival tile flips within 2 steps."
	)


func test_meld_and_burgeon_name_where_they_form() -> void:
	assert_eq(
		_trigger(MeldTrigger, TileWhere.Reach.ADJACENT, TileWhose.Owner.ANY).describe(),
		"Flips when a meld forms adjacent."
	)
	assert_eq(
		_trigger(BurgeonTrigger, TileWhere.Reach.WITHIN, TileWhose.Owner.ANY).describe(),
		"Flips when a burgeon forms within 2 steps."
	)


func test_present_counts_plural_tiles() -> void:
	var trigger := (
		_trigger(
			PresentTrigger, TileWhere.Reach.ANYWHERE, TileWhose.Owner.ANY, TileWhose.Kinship.SHARES
		)
		as PresentTrigger
	)
	trigger.threshold = 3
	assert_eq(
		trigger.describe(), "Flips when 3 or more tiles that share its domain are present anywhere."
	)


func test_a_trigger_on_this_tile_is_invalid() -> void:
	assert_false(_trigger(FlipsTrigger, TileWhere.Reach.THIS_TILE, TileWhose.Owner.ANY).is_valid())
	assert_true(_trigger(FlipsTrigger, TileWhere.Reach.ADJACENT, TileWhose.Owner.ANY).is_valid())


func test_a_present_threshold_below_one_is_invalid() -> void:
	var trigger := (
		_trigger(PresentTrigger, TileWhere.Reach.ANYWHERE, TileWhose.Owner.ANY) as PresentTrigger
	)
	trigger.threshold = 0
	assert_false(trigger.is_valid())


func test_each_event_names_its_glyph() -> void:
	assert_eq(PlacedTrigger.new().glyph_name(), &"placed")
	assert_eq(FlipsTrigger.new().glyph_name(), &"flips")
	assert_eq(MeldTrigger.new().glyph_name(), &"meld")
	assert_eq(BurgeonTrigger.new().glyph_name(), &"burgeon")
	assert_eq(PresentTrigger.new().glyph_name(), &"present")


func test_the_blight_reaches_names_the_space() -> void:
	assert_eq(
		_trigger(BlightTrigger, TileWhere.Reach.ADJACENT, TileWhose.Owner.ANY).describe(),
		"Flips when the blight reaches an adjacent space."
	)
	assert_eq(
		_trigger(BlightTrigger, TileWhere.Reach.WITHIN, TileWhose.Owner.ANY).describe(),
		"Flips when the blight reaches a space within 2 steps."
	)
	assert_eq(
		_trigger(BlightTrigger, TileWhere.Reach.ANYWHERE, TileWhose.Owner.ANY).describe(),
		"Flips when the blight reaches a space anywhere."
	)


func test_the_blight_reaching_this_tile_is_invalid() -> void:
	assert_false(
		_trigger(BlightTrigger, TileWhere.Reach.THIS_TILE, TileWhose.Owner.ANY).is_valid()
	)
