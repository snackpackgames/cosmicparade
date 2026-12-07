extends GutTest


func _where_whose(effect: TileEffect) -> TileEffect:
	effect.where = TileWhere.new()
	effect.whose = TileWhose.new()
	return effect


func _glaze() -> Glaze:
	var glaze := Glaze.new()
	glaze.glaze_name = "Copper"
	glaze.trigger = MeldTrigger.new()
	glaze.oxidation = GlazeVariant.new()
	glaze.oxidation.look_name = "Turquoise"
	glaze.oxidation.effect = _where_whose(ProjectAction.new())
	glaze.reduction = GlazeVariant.new()
	glaze.reduction.look_name = "Oxblood"
	glaze.reduction.effect = _where_whose(FlipAction.new())
	return glaze


func _clay() -> Clay:
	var clay := Clay.new()
	clay.clay_name = "Moss loam"
	clay.domains = [Domain.Kind.FOREST]
	clay.effect = _where_whose(RootAction.new())
	clay.trigger = BurgeonTrigger.new()
	return clay


func _lustre() -> Lustre:
	var lustre := Lustre.new()
	lustre.lustre_name = "Sap glow"
	return lustre


func test_identical_slots_make_identical_keys() -> void:
	var clay := _clay()
	var glaze := _glaze()
	var first := Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION)
	var second := Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION)
	assert_eq(first.key(), second.key())


func test_the_atmosphere_changes_the_key_and_the_front_only() -> void:
	var clay := _clay()
	var glaze := _glaze()
	var oxidised := Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION)
	var reduced := Tile.create(clay, glaze, Atmosphere.Kind.REDUCTION)
	assert_ne(oxidised.key(), reduced.key())
	assert_ne(oxidised.front_effect(), reduced.front_effect())
	assert_same(oxidised.back_effect(), reduced.back_effect())


func test_the_front_trigger_belongs_to_the_glaze_in_both_atmospheres() -> void:
	var glaze := _glaze()
	var clay := _clay()
	assert_same(Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION).front_trigger(), glaze.trigger)
	assert_same(Tile.create(clay, glaze, Atmosphere.Kind.REDUCTION).front_trigger(), glaze.trigger)


func test_with_lustre_returns_a_new_tile_with_the_same_base() -> void:
	var plain := Tile.create(_clay(), _glaze(), Atmosphere.Kind.OXIDATION)
	var lustred := plain.with_lustre(_lustre())
	assert_ne(lustred.key(), plain.key())
	assert_eq(lustred.base_key(), plain.key())
	assert_null(plain.lustre)


func test_a_lustred_tile_takes_no_second_lustre() -> void:
	var lustred := Tile.create(_clay(), _glaze(), Atmosphere.Kind.OXIDATION).with_lustre(_lustre())
	assert_null(lustred.with_lustre(_lustre()))


func test_display_name_and_domains() -> void:
	var tile := Tile.create(_clay(), _glaze(), Atmosphere.Kind.OXIDATION)
	assert_eq(tile.display_name(), "Moss loam · Copper Turquoise")
	assert_eq(
		tile.with_lustre(_lustre()).display_name(), "Moss loam · Copper Turquoise · ✦ Sap glow"
	)
	tile.domains().clear()
	assert_eq(tile.domains().size(), 1)
