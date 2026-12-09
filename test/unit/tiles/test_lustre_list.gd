extends GutTest


func _list(tiers: Array[int]) -> LustreList:
	var list := LustreList.new()
	for tier in tiers:
		var lustre := Lustre.new()
		lustre.tier = tier
		list.lustres.append(lustre)
	return list


func test_bond_tier_one_unlocks_only_tier_one() -> void:
	var list := _list([1, 2, 2])
	assert_eq(list.unlocked(1).size(), 1)
	assert_eq(list.unlocked(2).size(), 3)


func test_highest_tier() -> void:
	assert_eq(_list([1, 2, 2]).highest_tier(), 2)


func test_a_lustre_describes_with_its_spirit() -> void:
	var lustre := Lustre.new()
	lustre.ability = ManifestAction.new()
	lustre.spirit = SpiritDefinition.new()
	lustre.spirit.spirit_name = "Moss Warden"
	assert_eq(lustre.describe(), "Manifest the Moss Warden's presence.")
	assert_eq(ManifestAction.new().describe(), "Manifest the spirit's presence.")
