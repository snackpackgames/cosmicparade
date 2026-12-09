extends GutTest

var _roster: SpiritRoster
var _rules: SpiritRules


func before_each() -> void:
	_roster = load(SpiritRoster.PLACEHOLDER_PATH)
	_rules = load(SpiritRules.DEFAULT_PATH)


func _gift_names(gifts: Array[Gift]) -> Array:
	return gifts.map(func(gift: Gift) -> String: return gift.gift_name)


func _fruit_names(condition: AttractionCondition) -> Array:
	return condition.fruits.map(func(fruit: Fruit) -> String: return fruit.fruit_name)


func test_the_roster_has_three_spirits_in_order() -> void:
	var names := _roster.spirits.map(
		func(spirit: SpiritDefinition) -> String: return spirit.spirit_name
	)
	assert_eq(names, ["Moss Warden", "Ember Kit", "Cairn Owl"])
	assert_eq(_gift_names(_roster.gifts), ["Moon Lily", "Sun Daisy", "Ember Bloom"])


func test_every_spirit_has_one_list_of_three_tiers() -> void:
	for spirit in _roster.spirits:
		var list := _roster.lustre_list_for(spirit)
		assert_not_null(list, spirit.spirit_name)
		assert_eq(list.lustres.map(func(lustre: Lustre) -> int: return lustre.tier), [1, 2, 3])
		for lustre in list.lustres:
			assert_eq(lustre.spirit, spirit)


func test_each_spirit_matches_the_table() -> void:
	var expected := [
		["Moss Warden", Domain.Kind.FOREST, ["Moss Plum"], {Domain.Kind.FOREST: 1},
			["Moon Lily"], ["Sun Daisy"], "Moss Plum", Color(0.45, 0.8, 0.4)],
		["Ember Kit", Domain.Kind.FLAME, ["Ember Fig"], {Domain.Kind.FLAME: 2},
			["Sun Daisy"], ["Ember Bloom"], "Ember Fig", Color(0.95, 0.5, 0.2)],
		["Cairn Owl", Domain.Kind.STONE, ["Moss Plum"],
			{Domain.Kind.FOREST: 1, Domain.Kind.STONE: 1},
			["Ember Bloom"], ["Moon Lily"], "Moss Plum", Color(0.7, 0.7, 0.85)],
	]
	for i in expected.size():
		var spirit := _roster.spirits[i]
		var row: Array = expected[i]
		assert_eq(spirit.domain, row[1], spirit.spirit_name)
		assert_eq(_fruit_names(spirit.attraction), row[2])
		assert_eq(spirit.attraction.minimums, row[3])
		assert_eq(_gift_names(spirit.liked), row[4])
		assert_eq(_gift_names(spirit.loved), row[5])
		assert_eq(spirit.parting_seed.fruit_name, row[6])
		assert_eq(spirit.colour, row[7])


func test_the_new_lustres_reuse_the_wardens_abilities() -> void:
	var warden := _roster.lustre_list_for(_roster.spirits[0])
	for spirit_index in [1, 2]:
		var list := _roster.lustre_list_for(_roster.spirits[spirit_index])
		for i in 3:
			assert_eq(list.lustres[i].ability.describe(), warden.lustres[i].ability.describe())


func test_the_ladder() -> void:
	assert_eq(_rules.tier_for(0), 1)
	assert_eq(_rules.tier_for(99), 1)
	assert_eq(_rules.tier_for(100), 2)
	assert_eq(_rules.tier_for(300), 3)
	assert_eq(_rules.progress(50), 0.5)
	assert_eq(_rules.progress(200), 0.5)
	assert_eq(_rules.progress(300), 1.0)
	assert_eq(_rules.highest_tier(), 3)


func test_the_rules_hold_the_placeholder_values() -> void:
	assert_eq(_rules.tier_thresholds, [0, 100, 300] as Array[int])
	assert_eq(_rules.neutral_points, 10)
	assert_eq(_rules.liked_points, 25)
	assert_eq(_rules.loved_points, 50)
	assert_eq(_rules.summon_parades, 3)
	assert_eq(_rules.visitor_boon_reach, 1)
	assert_eq(_rules.summon_boon_reach, 2)
	assert_eq(_rules.starting_fruit, 4)
	assert_eq(_rules.starting_gifts, 5)
	assert_eq(_rules.starting_arrangements, 2)
	assert_eq(SpiritRules.ROMAN[2], "II")


func test_the_condition_reads_as_the_issue_example() -> void:
	assert_eq(_roster.spirits[2].attraction.describe(), "Moss Plum · Forest ≥ 1 and Stone ≥ 1")
