extends GutTest
## A fusion wears one authored colour, never a blend (adr/0004).

const FUSED := preload("res://data/realm/influence_effect/fused_placeholder.tres")

var _table: InfluenceEffectTable


func before_each() -> void:
	_table = load(InfluenceEffectTable.BOARD_PATH)


func test_a_fused_pair_wears_the_fused_entry() -> void:
	assert_eq(FusionTint.of([0, 4] as Array[int], _table), FUSED.color)


func test_one_domain_wears_its_own_colour() -> void:
	assert_eq(FusionTint.of([0] as Array[int], _table), InfluenceEffect.colour_of(Domain.Kind.FOREST))


func test_the_entry_with_most_domains_wins_over_singles() -> void:
	assert_eq(FusionTint.of([0, 1, 4] as Array[int], _table), FUSED.color)


func test_equal_entries_tie_to_the_earlier() -> void:
	assert_eq(
		FusionTint.of([1, 2] as Array[int], _table), InfluenceEffect.colour_of(Domain.Kind.GRASSLAND)
	)


func test_nothing_claimed_is_transparent() -> void:
	assert_eq(FusionTint.of([] as Array[int], _table), Color.TRANSPARENT)
