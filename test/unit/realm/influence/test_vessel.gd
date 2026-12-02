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
