extends GutTest
## A projector: projects its domain at its reach, from a spec or from a vessel, and draws the
## influence spilling past the board's edge.


func _fruit(domain: Domain.Kind) -> Fruit:
	var fruit := Fruit.new()
	fruit.fruit_name = "test fruit"
	fruit.domain = domain
	return fruit


func _projector(
	domain := Domain.Kind.FOREST, reach := 1, vessel: Vessel = null
) -> InfluenceProjector:
	var spec := InfluenceProjectionSpec.new()
	spec.domain = domain
	spec.reach = reach
	spec.from_vessel = vessel != null
	var projector: InfluenceProjector = add_child_autofree(InfluenceProjector.new())
	projector.configure(spec, vessel)
	return projector


func _at(hex: Vector2i) -> Array[Vector2i]:
	return [hex] as Array[Vector2i]


func test_it_projects_its_domain_at_its_reach() -> void:
	var zone := _projector(Domain.Kind.GALE, 2).zone_over(_at(Vector2i.ZERO))
	assert_eq(zone.domain, Domain.Kind.GALE)
	assert_eq(zone.hex_count(), 19)


func test_a_projector_reads_its_spec_once() -> void:
	var spec := InfluenceProjectionSpec.new()
	spec.domain = Domain.Kind.FLAME
	var projector: InfluenceProjector = autofree(InfluenceProjector.new())
	projector.configure(spec, null)
	spec.domain = Domain.Kind.FOREST
	assert_eq(projector.zone_over([Vector2i.ZERO] as Array[Vector2i]).domain, Domain.Kind.FLAME)


func test_an_empty_vessel_projects_nothing() -> void:
	var vessel: Vessel = autofree(Vessel.new())
	assert_null(_projector(Domain.Kind.FOREST, 2, vessel).zone_over(_at(Vector2i.ZERO)))


func test_a_projector_from_a_missing_vessel_projects_nothing() -> void:
	var spec := InfluenceProjectionSpec.new()
	spec.from_vessel = true
	var projector: InfluenceProjector = autofree(InfluenceProjector.new())
	projector.configure(spec, null)
	assert_null(projector.zone_over(_at(Vector2i.ZERO)))


func test_a_fed_vessel_projects_its_offerings_domain_at_its_own_reach() -> void:
	var vessel: Vessel = autofree(Vessel.new())
	var projector := _projector(Domain.Kind.FOREST, 2, vessel)
	vessel.accept_offering(_fruit(Domain.Kind.FLAME))
	var zone := projector.zone_over(_at(Vector2i.ZERO))
	assert_eq(zone.domain, Domain.Kind.FLAME, "the fruit supplies only the domain")
	assert_eq(zone.hex_count(), 19)
	assert_true(zone.covers(Vector2i(2, 0)), "the reach is the projector's")


func test_a_zone_wholly_on_the_board_spills_nothing() -> void:
	var projector := _projector()
	projector.show_spill(_at(Vector2i.ZERO), RealmGeometry.new())
	assert_eq(projector.spilled_hexes(), [] as Array[Vector2i])


func test_a_rim_placement_spills_the_coordinates_with_no_hex_under_them() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/59
	var projector := _projector()
	projector.show_spill(_at(Vector2i(3, -1)), RealmGeometry.new())
	assert_eq(projector.spilled_hexes().size(), 2)


func test_a_corner_placement_spills_more_than_a_rim_one() -> void:
	var projector := _projector()
	projector.show_spill(_at(Vector2i(3, 0)), RealmGeometry.new())
	assert_eq(projector.spilled_hexes().size(), 3)


func test_a_swell_leaves_less_to_spill() -> void:
	var geometry := RealmGeometry.new()
	geometry.swell()
	var projector := _projector()
	projector.show_spill(_at(Vector2i(3, -1)), geometry)
	assert_eq(projector.spilled_hexes(), [] as Array[Vector2i], "ring 4 fills it in")


func test_clearing_removes_the_spill() -> void:
	var projector := _projector()
	projector.show_spill(_at(Vector2i(3, -1)), RealmGeometry.new())
	projector.clear_spill()
	assert_eq(projector.spilled_hexes(), [] as Array[Vector2i])
	await get_tree().process_frame


func test_an_empty_vessel_spills_nothing() -> void:
	var vessel: Vessel = autofree(Vessel.new())
	var projector := _projector(Domain.Kind.FOREST, 1, vessel)
	projector.show_spill(_at(Vector2i(3, -1)), RealmGeometry.new())
	assert_eq(projector.spilled_hexes(), [] as Array[Vector2i])


func test_spill_posts_are_top_level_and_carry_no_collision() -> void:
	var projector := _projector()
	projector.show_spill(_at(Vector2i(3, -1)), RealmGeometry.new())
	assert_gt(projector.get_child_count(), 0)
	for child in projector.get_children():
		assert_false(child is CollisionObject3D)
		assert_true((child as Node3D).top_level)
	for coordinate in projector.spilled_hexes():
		var expected := HexCoordinates.center_of(coordinate)
		expected.y = InfluenceProjector.SPILL_HEIGHT * 0.5
		assert_eq(projector._spill[coordinate].position, expected)
