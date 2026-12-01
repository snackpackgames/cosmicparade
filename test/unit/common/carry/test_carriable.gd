extends GutTest
## The carry component: shape maths, rule ordering and announcements, on a node never added to
## the tree.


class RefusingRule:
	extends CarryRule
	var hex: Vector2i
	var requirement := CarryRequirement.new()

	func _init(refused_hex: Vector2i) -> void:
		hex = refused_hex

	func judge(_hexes: Array[Vector2i], _orientation: int, _origin: Vector2i) -> CarryVerdict:
		return CarryVerdict.new(false, [hex] as Array[Vector2i])

	func requirements() -> Array[CarryRequirement]:
		return [requirement] as Array[CarryRequirement]


func _carriable(offsets: Array[Vector2i], rules: Array[CarryRule] = []) -> Carriable:
	var carriable: Carriable = autofree(Carriable.new())  # never added to the tree, on purpose
	carriable.configure(offsets, 6, rules)
	return carriable


func test_the_grabbed_hex_stays_under_the_target_at_every_orientation() -> void:
	var carriable := _carriable(
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i]
	)
	carriable.grab_offset = Vector2i(1, 0)
	for orientation in 6:
		assert_has(carriable.hexes_at(Vector2i(4, -2), orientation), Vector2i(4, -2))


func test_the_origin_is_where_offset_zero_lands() -> void:
	var carriable := _carriable([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	carriable.grab_offset = Vector2i(1, 0)
	assert_eq(carriable.origin_at(Vector2i(3, 0), 0), Vector2i(2, 0))
	assert_eq(carriable.hexes_at(Vector2i(3, 0), 0)[0], carriable.origin_at(Vector2i(3, 0), 0))


func test_with_no_rules_every_target_is_allowed() -> void:
	var carriable := _carriable([Vector2i.ZERO] as Array[Vector2i])
	assert_true(carriable.verdict_at(Vector2i(50, 50), 0).allowed)


func test_the_first_refusing_rule_decides_the_verdict() -> void:
	var rules: Array[CarryRule] = [RefusingRule.new(Vector2i(1, 1)), RefusingRule.new(Vector2i(2, 2))]
	var carriable := _carriable([Vector2i.ZERO] as Array[Vector2i], rules)
	var verdict := carriable.verdict_at(Vector2i.ZERO, 0)
	assert_false(verdict.allowed)
	assert_eq(verdict.failing_hexes, [Vector2i(1, 1)] as Array[Vector2i])


func test_requirements_are_every_rules_requirements_in_order() -> void:
	var first := RefusingRule.new(Vector2i.ZERO)
	var second := RefusingRule.new(Vector2i.ZERO)
	var carriable := _carriable(
		[Vector2i.ZERO] as Array[Vector2i], [first, CarryRule.new(), second] as Array[CarryRule]
	)
	var described := carriable.describe_requirements()
	assert_eq(described.size(), 2)
	assert_same(described[0], first.requirement)
	assert_same(described[1], second.requirement)


func test_commit_announces_the_hexes_orientation_and_origin() -> void:
	var carriable := _carriable([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	carriable.grab_offset = Vector2i(1, 0)
	watch_signals(carriable)
	carriable.commit(Vector2i(3, 0), 2)
	assert_signal_emitted_with_parameters(
		carriable,
		"committed",
		[
			carriable.hexes_at(Vector2i(3, 0), 2),
			2,
			carriable.origin_at(Vector2i(3, 0), 2),
		]
	)


func test_lift_hold_and_restore_only_announce() -> void:
	var carriable := _carriable([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	watch_signals(carriable)
	carriable.lift()
	assert_signal_emit_count(carriable, "detached", 1)
	var hexes: Array[Vector2i] = [Vector2i(5, 5)]
	var verdict := CarryVerdict.new(true)
	carriable.hold(hexes, verdict)
	assert_signal_emitted_with_parameters(carriable, "held", [hexes, verdict])
	carriable.restore()
	assert_signal_emit_count(carriable, "restored", 1)
	assert_signal_not_emitted(carriable, "committed")
	assert_eq(carriable.offsets, [Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])


func test_the_pivot_at_a_turned_orientation_has_literal_hexes_and_origin() -> void:
	var carriable := _carriable([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	carriable.grab_offset = Vector2i(1, 0)
	assert_eq(
		carriable.hexes_at(Vector2i(3, 0), 1), [Vector2i(2, 1), Vector2i(3, 0)] as Array[Vector2i]
	)
	assert_eq(carriable.origin_at(Vector2i(3, 0), 1), Vector2i(2, 1))
