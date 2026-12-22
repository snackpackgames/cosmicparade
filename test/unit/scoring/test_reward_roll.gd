extends GutTest

const TIER_DIR := "res://data/scoring/reward_tier/"

var _roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)


func _tiers() -> Array[RewardTier]:
	var tiers: Array[RewardTier] = []
	for file in ["bronze", "silver", "gold"]:
		tiers.append(load(TIER_DIR + file + ".tres"))
	return tiers


func _face(kind: RewardFace.Kind, amount: int) -> RewardFace:
	var face := RewardFace.new()
	face.kind = kind
	face.amount = amount
	return face


func _tier_of(faces: Array[RewardFace]) -> RewardTier:
	var tier := RewardTier.new()
	tier.faces = faces
	return tier


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _clay_names(dice: Array[RewardDie]) -> Array[String]:
	var names: Array[String] = []
	for die in dice:
		var name := RewardText.item_name(die.item)
		if not names.has(name):
			names.append(name)
	return names


func test_the_tier_reached() -> void:
	var tiers := _tiers()
	var expected := ["Bronze", "Bronze", "Silver", "Silver", "Gold", "Gold"]
	var scores := [0, 14, 15, 29, 30, 99]
	for index in scores.size():
		assert_eq(RewardTier.reached(tiers, scores[index]).tier_name, expected[index])


func test_the_same_seed_rolls_the_same_dice() -> void:
	var tier := _tiers()[1]
	var no_modifiers: Array[RewardModifier] = []
	var first := RewardRoll.roll(4, tier, _roster, no_modifiers, _rng(7))
	var second := RewardRoll.roll(4, tier, _roster, no_modifiers, _rng(7))
	assert_eq(first.size(), 4)
	for index in first.size():
		assert_eq(first[index].face, second[index].face)
		assert_eq(first[index].item, second[index].item)


func test_clay_follows_the_ground() -> void:
	var tier := _tier_of([_face(RewardFace.Kind.CLAY, 1)])
	var modifiers: Array[RewardModifier] = [DomainShareModifier.new({0: 1.0})]
	var names := _clay_names(RewardRoll.roll(100, tier, _roster, modifiers, _rng(1)))
	assert_does_not_have(names, "Cinder clay")
	assert_has(names, "Moss loam")
	assert_has(names, "Ashwood clay")


func test_no_domain_on_the_ground_picks_evenly() -> void:
	var tier := _tier_of([_face(RewardFace.Kind.CLAY, 1)])
	var modifiers: Array[RewardModifier] = [DomainShareModifier.new({})]
	var names := _clay_names(RewardRoll.roll(100, tier, _roster, modifiers, _rng(1)))
	assert_eq(names.size(), 3)


func test_a_face_pays_one_item_in_its_amount() -> void:
	var tier := _tier_of([_face(RewardFace.Kind.CLAY, 3)])
	var no_modifiers: Array[RewardModifier] = []
	var dice := RewardRoll.roll(1, tier, _roster, no_modifiers, _rng(3))
	var materials := RewardRoll.materials_in(dice)
	assert_eq(materials.size(), 1)
	assert_eq(materials.values()[0], 3)
	assert_eq(RewardRoll.adherents_in(dice), 0)


func test_adherents_faces_pay_adherents() -> void:
	var tier := _tier_of([_face(RewardFace.Kind.ADHERENTS, 6)])
	var no_modifiers: Array[RewardModifier] = []
	var dice := RewardRoll.roll(3, tier, _roster, no_modifiers, _rng(3))
	assert_eq(RewardRoll.adherents_in(dice), 18)
	assert_true(RewardRoll.materials_in(dice).is_empty())


func test_the_tier_data() -> void:
	var expected := {
		"Bronze": [0, [4, 6, 8], [1, 1, 1]],
		"Silver": [15, [8, 12, 16], [2, 1, 2]],
		"Gold": [30, [15, 20, 25], [3, 2, 3]],
	}
	for tier in _tiers():
		var row: Array = expected[tier.tier_name]
		assert_eq(tier.min_score, row[0])
		var adherents: Array = []
		var materials: Array = []
		for face in tier.faces:
			assert_eq(face.weight, 1.0)
			if face.kind == RewardFace.Kind.ADHERENTS:
				adherents.append(face.amount)
			else:
				materials.append(face.amount)
		assert_eq(adherents, row[1])
		assert_eq(materials, row[2])
