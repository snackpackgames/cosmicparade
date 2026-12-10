extends GutTest
## The spirit circle: who is met, who visits, summons, gifts and the boons they project.
## https://github.com/snackpackgames/cosmicparade/issues/273

const ALTAR_HEXES: Array[Vector2i] = [Vector2i(0, 0)]

var _state: RealmState
var _roster: SpiritRoster
var _rules: SpiritRules
var _stock: SpiritStock
var _circle: SpiritCircle


func before_each() -> void:
	_state = RealmState.new(RealmGeometry.new())
	_roster = load(SpiritRoster.PLACEHOLDER_PATH)
	_rules = load(SpiritRules.DEFAULT_PATH)
	_stock = SpiritStock.starting(_roster, _rules)
	_circle = SpiritCircle.new(_roster, _rules, _stock)


func _moss_plum() -> Fruit:
	return load("res://data/realm/fruit/moss_plum.tres")


func _moon_lily() -> Gift:
	return load("res://data/spirits/gift/moon_lily.tres")


func _sun_daisy() -> Gift:
	return load("res://data/spirits/gift/sun_daisy.tres")


func _ember_bloom() -> Gift:
	return load("res://data/spirits/gift/ember_bloom.tres")


func _warden() -> SpiritRecord:
	return _circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))


func _owl() -> SpiritRecord:
	return _circle.record_for(load("res://data/spirits/spirit/cairn_owl.tres"))


# A shrine posed and placed on the state, holding a Moss Plum, the way `test_realm.gd`'s
# `_fed_shrine` leaves one.
func _fed_shrine(hex: Vector2i) -> BoardPiece:
	var piece: BoardPiece = autofree(
		BoardPiece.create(load("res://data/realm/shrine/plain_shrine.tres"), _state)
	)
	piece.set_pose(0, [hex] as Array[Vector2i])
	_state.place(piece)
	piece.vessel().accept_offering(_moss_plum())
	return piece


func _judge() -> void:
	_circle.judge(_state.vessel_placements(), _state.zones())


func _round() -> void:
	_circle.begin_parade()
	_judge()


# The Warden met at a shrine that is then emptied, so it is away with one seed in stock.
func _warden_met_and_away() -> void:
	var shrine := _fed_shrine(Vector2i(-2, 0))
	_judge()
	shrine.vessel().empty()
	_judge()


func test_a_matching_shrine_draws_the_warden_and_meets_it() -> void:
	var shrine := _fed_shrine(Vector2i(-2, 0))
	_judge()
	var warden := _warden()
	assert_eq(warden.state, SpiritRecord.State.VISITING)
	assert_eq(warden.shrine, shrine)
	assert_true(warden.is_met())
	assert_true(warden.is_present())


func test_short_influence_shows_an_outline_and_nothing_else() -> void:
	var shrine := _fed_shrine(Vector2i(-2, 0))
	_judge()
	var owl := _owl()
	assert_eq(owl.state, SpiritRecord.State.UNMET, "no Stone influence on the shrine's hex")
	assert_eq(owl.outline_shrine, shrine)
	assert_false(owl.is_met())
	assert_null(_warden().outline_shrine, "a spirit that arrived has no outline")


func test_a_visitor_stays_while_its_fruit_remains_even_if_influence_drops() -> void:
	_fed_shrine(Vector2i(-2, 0))
	_judge()
	_circle.judge(_state.vessel_placements(), [] as Array[InfluenceZone])
	assert_eq(_warden().state, SpiritRecord.State.VISITING)


func test_a_visitor_whose_shrine_is_gone_leaves_a_seed() -> void:
	_warden_met_and_away()
	assert_eq(_warden().state, SpiritRecord.State.AWAY)
	assert_true(_warden().is_met(), "away is still met")
	assert_eq(_stock.seeds(_moss_plum()), 1)


func test_a_visitor_whose_shrine_is_removed_leaves_a_seed() -> void:
	var shrine := _fed_shrine(Vector2i(-2, 0))
	_judge()
	_state.remove(shrine)
	_judge()
	assert_eq(_warden().state, SpiritRecord.State.AWAY)
	assert_eq(_stock.seeds(_moss_plum()), 1)


func test_a_carried_shrine_keeps_its_visitor() -> void:
	var shrine := _fed_shrine(Vector2i(-2, 0))
	_judge()
	_state.remove(shrine)
	shrine.set_pose(0, [Vector2i(-3, 1)] as Array[Vector2i])
	_state.place(shrine)
	_judge()
	assert_eq(_warden().state, SpiritRecord.State.VISITING)
	assert_eq(_warden().shrine, shrine)


func test_two_matching_shrines_draw_a_spirit_to_the_first_in_hex_order() -> void:
	_fed_shrine(Vector2i(2, 0))
	var first := _fed_shrine(Vector2i(-2, 0))
	_judge()
	assert_eq(_warden().shrine, first)


func test_an_away_spirit_returns_when_its_fruit_is_offered_again() -> void:
	_warden_met_and_away()
	_state.vessel_placements()[0].vessel().accept_offering(_moss_plum())
	_judge()
	assert_eq(_warden().state, SpiritRecord.State.VISITING)
	assert_eq(_stock.seeds(_moss_plum()), 1, "returning leaves no second seed")


func test_summon_refusals_in_order() -> void:
	var warden := _warden()
	assert_eq(_circle.summon_refusal(warden), "Not met yet")
	_warden_met_and_away()
	_stock.arrangements = 0
	assert_eq(_circle.summon_refusal(warden), "No flower arrangement")
	assert_eq(_circle.summon(warden), "No flower arrangement")
	assert_eq(warden.state, SpiritRecord.State.AWAY, "a refused summon changes nothing")
	_stock.arrangements = 1
	assert_eq(_circle.summon(warden), "")
	assert_eq(_circle.summon_refusal(warden), "Already summoned")


func test_summoning_costs_one_arrangement_and_lasts_three_parades() -> void:
	_warden_met_and_away()
	var warden := _warden()
	var arrangements := _stock.arrangements
	assert_eq(_circle.summon(warden), "")
	assert_eq(warden.state, SpiritRecord.State.SUMMONED)
	assert_true(warden.is_present())
	assert_eq(_stock.arrangements, arrangements - 1)
	assert_eq(_circle.lustres_left(warden), 1)
	_round()
	_round()
	assert_eq(warden.state, SpiritRecord.State.SUMMONED, "two parades in, still summoned")
	_round()
	assert_eq(warden.state, SpiritRecord.State.AWAY)
	assert_eq(_stock.seeds(_moss_plum()), 1, "an ended summon leaves no seed")


func test_an_ended_summon_visits_a_shrine_with_its_fruit_or_goes_away() -> void:
	_warden_met_and_away()
	var warden := _warden()
	_circle.summon(warden)
	var shrine := _fed_shrine(Vector2i(2, 0))
	_round()
	_round()
	_round()
	assert_eq(warden.state, SpiritRecord.State.VISITING)
	assert_eq(warden.shrine, shrine)


func test_an_ended_summon_returns_to_the_shrine_it_visited_first() -> void:
	_fed_shrine(Vector2i(-2, 0))
	var earlier := _fed_shrine(Vector2i(2, 0))
	_circle.judge([earlier] as Array[BoardPiece], _state.zones())
	var warden := _warden()
	assert_eq(warden.shrine, earlier)
	_circle.summon(warden)
	_round()
	_round()
	_round()
	assert_eq(warden.shrine, earlier, "before the first shrine in hex order")


func test_lustres_left_counts_down_and_resets_each_parade() -> void:
	_warden_met_and_away()
	var warden := _warden()
	assert_eq(_circle.lustres_left(warden), 0, "only a summoned spirit lustres")
	_circle.summon(warden)
	warden.lustres_used = 1
	assert_eq(_circle.lustres_left(warden), 0)
	_circle.begin_parade()
	assert_eq(_circle.lustres_left(warden), 1)


func test_gifts() -> void:
	var warden := _warden()
	assert_eq(_circle.gift_refusal(warden, _sun_daisy()), "Not in the realm")
	_fed_shrine(Vector2i(-2, 0))
	_judge()
	assert_false(warden.discovered.has(_sun_daisy()))
	assert_eq(_circle.give(warden, _sun_daisy()), "")
	assert_eq(warden.bond, 50, "the Warden loves a Sun Daisy")
	assert_true(warden.discovered.has(_sun_daisy()), "a taste is discovered by giving")
	assert_eq(_stock.gifts(_sun_daisy()), _rules.starting_gifts - 1)
	assert_eq(_circle.give(warden, _moon_lily()), "Gifted this parade")
	assert_eq(warden.bond, 50)
	_circle.begin_parade()
	assert_eq(_circle.give(warden, _moon_lily()), "", "a new parade allows another gift")
	assert_eq(warden.bond, 75, "liked is 25")
	_circle.begin_parade()
	_circle.give(warden, _ember_bloom())
	assert_eq(warden.bond, 85, "neutral is 10")


func test_a_gift_runs_out() -> void:
	_fed_shrine(Vector2i(-2, 0))
	_judge()
	for i in _rules.starting_gifts:
		assert_true(_stock.take_gift(_moon_lily()))
	assert_eq(_circle.gift_refusal(_warden(), _moon_lily()), "No Moon Lily left")


func test_taste_of() -> void:
	var warden := _warden()
	assert_eq(warden.taste_of(_sun_daisy()), SpiritRecord.Taste.LOVED)
	assert_eq(warden.taste_of(_moon_lily()), SpiritRecord.Taste.LIKED)
	assert_eq(warden.taste_of(_ember_bloom()), SpiritRecord.Taste.NEUTRAL)


func test_tier_follows_bond_once_met() -> void:
	var warden := _warden()
	assert_eq(_circle.tier_of(warden), 0, "an unmet spirit has no tier")
	assert_eq(_circle.met_count(), 0)
	_fed_shrine(Vector2i(-2, 0))
	_judge()
	assert_eq(_circle.tier_of(warden), 1, "tier I comes at meeting")
	assert_eq(_circle.met_count(), 1)
	_circle.add_bond(warden, 100)
	assert_eq(_circle.tier_of(warden), 2)


func test_boon_zones() -> void:
	assert_eq(_circle.boon_zones(ALTAR_HEXES).size(), 0, "nobody present, no boon")
	var shrine := _fed_shrine(Vector2i(-2, 0))
	_judge()
	var visiting := _circle.boon_zones(ALTAR_HEXES)
	assert_eq(visiting.size(), 1)
	assert_eq(visiting[0].domain, Domain.Kind.FOREST)
	assert_eq(
		visiting[0].hex_count(),
		InfluenceZone.project(Domain.Kind.FOREST, shrine.hexes, 1).hex_count()
	)
	assert_true(visiting[0].covers(Vector2i(-1, 0)), "reach 1 from the shrine")
	assert_false(visiting[0].covers(Vector2i(0, 0)))
	shrine.vessel().empty()
	_judge()
	_circle.summon(_warden())
	var summoned := _circle.boon_zones(ALTAR_HEXES)
	assert_eq(summoned.size(), 1)
	assert_true(summoned[0].covers(Vector2i(2, 0)), "reach 2 from the Altar")
	assert_false(summoned[0].covers(Vector2i(-3, 0)), "three steps is past reach 2")


func test_every_mutation_emits_changed() -> void:
	watch_signals(_circle)
	_fed_shrine(Vector2i(-2, 0))
	_judge()
	_circle.give(_warden(), _sun_daisy())
	_circle.add_bond(_warden(), 1)
	_circle.begin_parade()
	assert_signal_emit_count(_circle, "changed", 4)


# The card reads progress through the circle, which holds the rules.
# https://github.com/snackpackgames/cosmicparade/issues/277
func test_progress_toward_the_next_tier() -> void:
	var record := _warden()
	record.state = SpiritRecord.State.VISITING
	record.bond = 50
	assert_almost_eq(_circle.progress_of(record), 0.5, 0.001)
	assert_false(_circle.is_at_top_tier(record))
	assert_eq(_circle.bond_for_tier(3), 300)
	record.bond = 300
	assert_true(_circle.is_at_top_tier(record))
	assert_eq(_circle.progress_of(record), 1.0)


# Lustring belongs to a summoned spirit, up to its tier per parade.
# https://github.com/snackpackgames/cosmicparade/issues/278
func _lustre(lustre_name: String) -> Lustre:
	for list in _roster.lustre_lists:
		for candidate in list.lustres:
			if candidate.lustre_name == lustre_name:
				return candidate
	return null


func _kiln_with_a_tile() -> Array:
	var tile_roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)
	var cabinet := Cabinet.new(load(BagRules.DEFAULT_PATH))
	var kiln := Kiln.new(tile_roster, MaterialStock.starting(tile_roster), cabinet)
	var tile := Tile.create(tile_roster.clays[0], tile_roster.glazes[0], Atmosphere.Kind.OXIDATION)
	cabinet.add(tile, 3)
	return [kiln, tile]


func _summoned_warden() -> SpiritRecord:
	_warden_met_and_away()
	var warden := _warden()
	_circle.summon(warden)
	return warden


func test_lustre_refusals() -> void:
	var warden := _warden()
	assert_eq(_circle.lustre_refusal(warden, _lustre("Sap glow")), "Only a summoned spirit lustres")
	_summoned_warden()
	assert_eq(_circle.lustre_refusal(warden, _lustre("Sap glow")), "")
	assert_eq(
		_circle.lustre_refusal(warden, _lustre("Ember glow")),
		"Only a summoned spirit lustres",
		"another spirit's lustre"
	)
	assert_eq(_circle.lustre_refusal(warden, _lustre("Deep roots")), "Needs bond tier II")
	warden.lustres_used = 1
	assert_eq(_circle.lustre_refusal(warden, _lustre("Sap glow")), "No lustres left this parade")


func test_lustring_spends_one_of_the_parade() -> void:
	var warden := _summoned_warden()
	var made := _kiln_with_a_tile()
	var kiln: Kiln = made[0]
	var tile: Tile = made[1]
	var lustred := _circle.lustre(warden, kiln, tile, _lustre("Sap glow"))
	assert_not_null(lustred)
	assert_eq(lustred.lustre, _lustre("Sap glow"))
	assert_eq(warden.lustres_used, 1)
	assert_null(_circle.lustre(warden, kiln, tile, _lustre("Sap glow")), "spent")
	assert_eq(kiln.cabinet.count(tile), 2)


func test_a_refused_kiln_spends_nothing() -> void:
	var warden := _summoned_warden()
	var made := _kiln_with_a_tile()
	var kiln: Kiln = made[0]
	var tile: Tile = made[1]
	var lustred := tile.with_lustre(_lustre("Sap glow"))
	assert_null(_circle.lustre(warden, kiln, lustred, _lustre("Sap glow")))
	assert_eq(warden.lustres_used, 0)


func test_summoned_lists_summoned_records_in_roster_order() -> void:
	assert_eq(_circle.summoned(), [] as Array[SpiritRecord])
	var warden := _summoned_warden()
	assert_eq(_circle.summoned(), [warden] as Array[SpiritRecord])
	assert_eq(_circle.lustres_of(warden), _roster.lustre_list_for(warden.definition).lustres)
