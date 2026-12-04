extends GutTest
## Spawn conditions read a seam's domains and depth, nothing else.


func _seam(inside: Dictionary = {}, outside: Dictionary = {}, on_board := true) -> SeamContext:
	var seam := SeamContext.new()
	seam.inside_counts = inside
	seam.outside_counts = outside
	seam.outside_on_board = on_board
	return seam


func _count(
	side: DomainCountCondition.Side, domain: Domain.Kind, minimum: int, maximum := -1
) -> DomainCountCondition:
	var condition := DomainCountCondition.new()
	condition.side = side
	condition.domain = domain
	condition.minimum = minimum
	condition.maximum = maximum
	return condition


func _drop(minimum: int) -> DropCondition:
	var condition := DropCondition.new()
	condition.minimum = minimum
	return condition


func test_inside_domain_minimum() -> void:
	var condition := _count(DomainCountCondition.Side.INSIDE, Domain.Kind.FOREST, 1)
	assert_true(condition.holds(_seam({Domain.Kind.FOREST: 1})))
	assert_false(condition.holds(_seam()))


func test_outside_maximum_zero_holds_on_the_void() -> void:
	var condition := _count(DomainCountCondition.Side.OUTSIDE, Domain.Kind.FLAME, 0, 0)
	assert_true(condition.holds(_seam({}, {}, false)))
	assert_false(condition.holds(_seam({}, {Domain.Kind.FLAME: 1})))


func test_outside_minimum_fails_on_the_void() -> void:
	var condition := _count(DomainCountCondition.Side.OUTSIDE, Domain.Kind.STONE, 1)
	assert_false(condition.holds(_seam({}, {}, false)))


func test_drop_holds_going_down_and_fails_going_up_or_off_board() -> void:
	var condition := _drop(1)
	var seam := _seam()
	seam.inside_depth = 1
	seam.outside_depth = 0
	assert_true(condition.holds(seam))
	seam.inside_depth = 0
	seam.outside_depth = 1
	assert_false(condition.holds(seam))
	seam.inside_depth = 1
	seam.outside_depth = 0
	seam.outside_on_board = false
	assert_false(condition.holds(seam))


func test_void_condition_holds_only_off_board() -> void:
	var condition := VoidCondition.new()
	assert_true(condition.holds(_seam({}, {}, false)))
	assert_false(condition.holds(_seam()))


func test_region_size_minimum() -> void:
	var condition := RegionSizeCondition.new()
	condition.minimum = 3
	var seam := _seam()
	seam.region_interior_size = 3
	assert_true(condition.holds(seam))
	seam.region_interior_size = 2
	assert_false(condition.holds(seam))


func test_first_failure_names_the_second_condition() -> void:
	var feature := TerrainFeature.new()
	var first := _count(DomainCountCondition.Side.INSIDE, Domain.Kind.FOREST, 1)
	var second := _drop(1)
	feature.conditions = [first, second] as Array[SpawnCondition]
	assert_eq(feature.first_failure(_seam({Domain.Kind.FOREST: 1})), second)
	assert_false(feature.qualifies(_seam({Domain.Kind.FOREST: 1})))


func test_describe_names_each_condition() -> void:
	assert_eq(_drop(1).describe(), "drop >= 1")
	assert_eq(VoidCondition.new().describe(), "outside is the void")
