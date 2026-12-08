extends GutTest


func test_a_glaze_picks_its_variant_by_atmosphere() -> void:
	var glaze := Glaze.new()
	glaze.oxidation = GlazeVariant.new()
	glaze.reduction = GlazeVariant.new()
	assert_same(glaze.variant(Atmosphere.Kind.OXIDATION), glaze.oxidation)
	assert_same(glaze.variant(Atmosphere.Kind.REDUCTION), glaze.reduction)


func test_a_two_domain_clay_names_both() -> void:
	var clay := Clay.new()
	clay.domains = [Domain.Kind.FOREST, Domain.Kind.FLAME]
	assert_eq(clay.domain_names(), "Forest and Flame")


func test_atmosphere_names() -> void:
	assert_eq(Atmosphere.name_of(Atmosphere.Kind.OXIDATION), "Oxidation")
	assert_eq(Atmosphere.name_of(Atmosphere.Kind.REDUCTION), "Reduction")
