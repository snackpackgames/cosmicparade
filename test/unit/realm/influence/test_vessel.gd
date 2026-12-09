extends GutTest
## The shrine's vessel: holds an offering only once fed.


func _fruit(domain: Domain.Kind) -> Fruit:
	var fruit := Fruit.new()
	fruit.fruit_name = "test fruit"
	fruit.domain = domain
	return fruit


func test_it_holds_an_offering_only_once_fed() -> void:
	var vessel: Vessel = autofree(Vessel.new())
	assert_false(vessel.holds_offering())
	vessel.accept_offering(_fruit(Domain.Kind.FOREST))
	assert_true(vessel.holds_offering())
	vessel.empty()
	assert_false(vessel.holds_offering())


func test_two_vessels_do_not_share_contents() -> void:
	var first: Vessel = autofree(Vessel.new())
	var second: Vessel = autofree(Vessel.new())
	first.accept_offering(_fruit(Domain.Kind.FOREST))
	assert_false(second.holds_offering(), "feeding one must not feed the other")


func test_a_vessel_counts_down_and_lapses() -> void:
	var vessel: Vessel = autofree(Vessel.new())
	vessel.accept_offering(_fruit(Domain.Kind.FOREST), 2)
	assert_false(vessel.count_down())
	assert_eq(vessel.parades_left, 1)
	assert_true(vessel.count_down())
	assert_false(vessel.holds_offering())


func test_an_offering_defaults_to_the_fruits_duration() -> void:
	var vessel: Vessel = autofree(Vessel.new())
	var fruit := _fruit(Domain.Kind.FOREST)
	fruit.lasts = 3
	vessel.accept_offering(fruit)
	assert_eq(vessel.parades_left, 3)


func test_an_empty_vessel_never_lapses() -> void:
	var vessel: Vessel = autofree(Vessel.new())
	assert_false(vessel.count_down())
