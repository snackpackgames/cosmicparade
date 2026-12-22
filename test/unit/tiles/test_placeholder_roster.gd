extends GutTest

const EXPECTED := {
	"Moss loam": ["Root each adjacent own tile.", "Flips when a burgeon forms within 2 steps."],
	"Cinder clay":
	[
		"Project this tile's domain influence within 2 steps.",
		"Flips when an adjacent rival tile is placed."
	],
	"Ashwood clay":
	[
		"Flip each adjacent rival tile whose domain differs.",
		"Flips when 3 or more tiles that share its domain are present anywhere."
	],
	"Copper":
	[
		"Flips when a meld forms adjacent.",
		"Project this tile's domain influence onto adjacent tiles.",
		"Flip each adjacent tile whose domain differs."
	],
	"Iron":
	[
		"Flips when an adjacent own tile flips.",
		"Root this tile once for each adjacent own tile.",
		"Root each adjacent tile that shares its domain."
	],
	"Cobalt":
	[
		"Flips when a rival tile flips within 2 steps.",
		"Flip each adjacent rival tile.",
		"Project this tile's domain influence once for each own tile within 2 steps."
	],
	"Sap glow": ["Root this tile."],
	"Deep roots": ["Leave a blessing here when this tile returns."],
	"Warden's grove": ["Manifest the Moss Warden's presence."],
}

var _roster: TileRoster
var _rules: BagRules


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_rules = load(BagRules.DEFAULT_PATH)


func _effects_and_triggers() -> Array:
	var rules: Array = []
	for clay in _roster.clays:
		rules.append(clay.effect)
		rules.append(clay.trigger)
	for glaze in _roster.glazes:
		rules.append(glaze.trigger)
		rules.append(glaze.oxidation.effect)
		rules.append(glaze.reduction.effect)
	for lustre in (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0].lustres:
		rules.append(lustre.ability)
	return rules


func test_the_roster_has_three_clays_three_glazes_two_fuels_and_three_lustres() -> void:
	assert_eq(_roster.clays.size(), 3)
	assert_eq(_roster.glazes.size(), 3)
	assert_eq(_roster.fuels.size(), 2)
	assert_eq((load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0].lustres.size(), 3)


func test_every_placeholder_sentence() -> void:
	for clay in _roster.clays:
		assert_eq([clay.effect.describe(), clay.trigger.describe()], EXPECTED[clay.clay_name])
	for glaze in _roster.glazes:
		var actual := [
			glaze.trigger.describe(),
			glaze.oxidation.effect.describe(),
			glaze.reduction.effect.describe(),
		]
		assert_eq(actual, EXPECTED[glaze.glaze_name])
	for lustre in (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0].lustres:
		assert_eq([lustre.describe()], EXPECTED[lustre.lustre_name])


func test_every_rule_is_valid_and_no_slot_uses_a_lustre_only_action() -> void:
	for clay in _roster.clays:
		assert_true(clay.effect.is_valid() and not clay.effect.lustre_only(), clay.clay_name)
		assert_true(clay.trigger.is_valid(), clay.clay_name)
	for glaze in _roster.glazes:
		assert_true(glaze.trigger.is_valid(), glaze.glaze_name)
		for variant in [glaze.oxidation, glaze.reduction]:
			assert_true(variant.effect.is_valid(), variant.look_name)
			assert_false(variant.effect.lustre_only(), variant.look_name)
	for lustre in (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0].lustres:
		assert_true(lustre.ability.is_valid(), lustre.lustre_name)


func test_the_set_covers_every_vocabulary_entry() -> void:
	var scripts := {}
	var reaches := {}
	var owners := {}
	var kinships := {}
	var has_for_each := false
	for rule in _effects_and_triggers():
		scripts[rule.get_script()] = true
		reaches[rule.where.reach] = true
		owners[rule.whose.owner] = true
		kinships[rule.whose.kinship] = true
		if rule is TileEffect and rule.for_each != null:
			has_for_each = true
			reaches[rule.for_each.where.reach] = true
			owners[rule.for_each.whose.owner] = true
			kinships[rule.for_each.whose.kinship] = true
	for script in [
		FlipAction,
		ProjectAction,
		RootAction,
		BlessAction,
		ManifestAction,
		PlacedTrigger,
		FlipsTrigger,
		MeldTrigger,
		BurgeonTrigger,
		PresentTrigger,
	]:
		assert_true(scripts.has(script), "uses %s" % script.get_global_name())
	assert_eq(reaches.size(), 4)
	assert_eq(owners.size(), 3)
	assert_eq(kinships.size(), 3)
	assert_true(has_for_each)


func test_every_glaze_colour_stays_clear_of_the_roster_domain_colours() -> void:
	for glaze in _roster.glazes:
		for variant in [glaze.oxidation, glaze.reduction]:
			var glaze_point := Vector3(variant.colour.r, variant.colour.g, variant.colour.b)
			for clay in _roster.clays:
				for kind in clay.domains:
					var rim := TileColours.domain(kind)
					var distance := glaze_point.distance_to(Vector3(rim.r, rim.g, rim.b))
					assert_gte(distance, 0.3, "%s vs %s" % [variant.look_name, clay.clay_name])


func test_starting_stock_and_bag_rules() -> void:
	assert_eq(_roster.starting_clay, 8)
	assert_eq(_roster.starting_glaze, 8)
	assert_eq(_roster.starting_fuel, 12)
	assert_eq([_rules.min_size, _rules.max_size, _rules.copy_cap, _rules.shortlist], [12, 20, 3, 3])


func test_a_fresh_stock_can_fill_one_bag() -> void:
	assert_gte(_roster.clays.size() * _roster.starting_clay, _rules.min_size)
	var base_tiles := _roster.clays.size() * _roster.glazes.size() * 2
	assert_gte(base_tiles * _rules.copy_cap, _rules.min_size)
