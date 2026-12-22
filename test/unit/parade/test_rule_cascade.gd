extends GutTest

const REACH := TileWhere.Reach
const KIND := PageantEvent.Kind
const FOREST := Domain.Kind.FOREST
const FLAME := Domain.Kind.FLAME

var board: ParadeBoard
var cascade: RuleCascade


func before_each() -> void:
	board = ParadeBoard.new(3, [] as Array[Vector2i])
	cascade = RuleCascade.new(board)


func _effect(effect: TileEffect, reach := REACH.ADJACENT, steps := 1) -> TileEffect:
	effect.where = ParadeTestTiles.place(reach, steps)
	effect.whose = ParadeTestTiles.whose()
	return effect


func _trigger(trigger: TileTrigger, reach := REACH.ADJACENT, steps := 1) -> TileTrigger:
	trigger.where = ParadeTestTiles.place(reach, steps)
	trigger.whose = ParadeTestTiles.whose()
	return trigger


func _flipper() -> TileEffect:
	return _effect(FlipAction.new())


func _place(domains: Array, hex: Vector2i, parts := {}) -> Array[PageantEvent]:
	return cascade.place(ParadeTestTiles.tile(domains, parts), hex)


func _kinds(log: Array[PageantEvent]) -> Array:
	return log.map(func(event: PageantEvent) -> KIND: return event.kind)


func _hexes_of(log: Array[PageantEvent], kind: KIND) -> Array:
	var hexes := []
	for event in log:
		if event.kind == kind:
			hexes.append(event.hex)
	return hexes


func _count(log: Array[PageantEvent], kind: KIND) -> int:
	return _hexes_of(log, kind).size()


## Both faces flip when an adjacent tile is placed.
func _flips_on_placement() -> Dictionary:
	return {
		"front_trigger": _trigger(PlacedTrigger.new()),
		"back_trigger": _trigger(PlacedTrigger.new()),
	}


func test_events_resolve_first_in_first_out() -> void:
	_place([FOREST], Vector2i(-2, 0))
	_place([FOREST], Vector2i(1, 0))
	_place([FOREST], Vector2i(-1, 0), {"back": _flipper()})
	var log := _place([FOREST], Vector2i.ZERO, {"front": _flipper()})
	assert_eq(
		_hexes_of(log, KIND.FLIPPED),
		[Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-2, 0), Vector2i(0, 0)],
	)


func test_two_tiles_that_flip_each_other_stop() -> void:
	var each_other := {
		"front_trigger": _trigger(FlipsTrigger.new()),
		"back_trigger": _trigger(FlipsTrigger.new()),
	}
	_place([FOREST], Vector2i.ZERO, each_other)
	_place([FOREST], Vector2i(1, 0), each_other)
	var log := _place([FOREST], Vector2i(-1, 0), {"front": _flipper()})
	assert_eq(_hexes_of(log, KIND.FLIPPED), [Vector2i.ZERO, Vector2i(1, 0)])


func test_a_second_flip_returns_the_tile() -> void:
	_place([FOREST], Vector2i.ZERO, _flips_on_placement())
	var placed := board.tile_at(Vector2i.ZERO)
	_place([FOREST], Vector2i(1, 0))
	assert_eq(placed.flips, 1)
	assert_false(placed.front_up)
	var log := _place([FOREST], Vector2i(-1, 0))
	assert_eq(cascade.returned, [placed.tile])
	assert_null(board.tile_at(Vector2i.ZERO))
	assert_eq(log.back().kind, KIND.RETURNED)


func test_a_root_guards_a_later_arrival_once() -> void:
	_place([FOREST], Vector2i.ZERO, {"front": _effect(RootAction.new())})
	_place([FOREST], Vector2i(1, 0))
	var target := board.tile_at(Vector2i(1, 0))
	assert_eq(cascade.charges_on(target), 1)
	var log := _place([FOREST], Vector2i(2, 0), {"front": _flipper()})
	assert_eq(_hexes_of(log, KIND.SHIELDED), [Vector2i(1, 0)])
	assert_eq(target.flips, 0)
	_place([FOREST], Vector2i(2, -1), {"front": _flipper()})
	assert_eq(target.flips, 1)


func test_a_guard_ends_when_its_rooter_turns() -> void:
	_place([FOREST], Vector2i.ZERO, {"front": _effect(RootAction.new())})
	_place([FOREST], Vector2i(1, 0))
	var target := board.tile_at(Vector2i(1, 0))
	_place([FOREST], Vector2i(-1, 0), {"front": _flipper()})
	assert_eq(board.tile_at(Vector2i.ZERO).flips, 1)
	assert_eq(cascade.charges_on(target), 0)


func test_a_tallied_projection_reaches_further_per_match() -> void:
	_place([FLAME], Vector2i(1, 0))
	_place([FLAME], Vector2i(-1, 0))
	var project := _effect(ProjectAction.new(), REACH.THIS_TILE)
	project.for_each = TileTally.new()
	project.for_each.where = ParadeTestTiles.place(REACH.WITHIN, 2)
	project.for_each.whose = ParadeTestTiles.whose(TileWhose.Owner.OWN)
	_place([FOREST], Vector2i.ZERO, {"front": project})
	assert_has(board.domains_on(Vector2i(0, 2)), FOREST)
	assert_does_not_have(board.domains_on(Vector2i(0, 3)), FOREST)
	_place([FLAME], Vector2i(0, -1))
	assert_does_not_have(board.domains_on(Vector2i(0, 3)), FOREST)


func test_present_counts_other_tiles_only() -> void:
	var present := PresentTrigger.new()
	present.threshold = 3
	var parts := {"front_trigger": _trigger(present, REACH.ANYWHERE)}
	_place([FOREST], Vector2i(1, 0))
	_place([FOREST], Vector2i(-1, 0))
	_place([FOREST], Vector2i.ZERO, parts)
	assert_eq(board.tile_at(Vector2i.ZERO).flips, 0)
	_place([FOREST], Vector2i(0, -1))
	assert_eq(board.tile_at(Vector2i.ZERO).flips, 1)


func test_a_meld_trigger_reads_the_meld_s_hexes() -> void:
	_place([FOREST], Vector2i.ZERO, {"front_trigger": _trigger(MeldTrigger.new())})
	_place([FOREST], Vector2i(1, 0))
	_place([FLAME], Vector2i(2, 0))
	assert_eq(board.tile_at(Vector2i.ZERO).flips, 1)


func test_a_held_overlap_is_announced_once_and_again_after_it_is_lost() -> void:
	_place([FOREST], Vector2i.ZERO)
	var log := _place([FOREST], Vector2i(1, 0))
	assert_eq(_count(log, KIND.BURGEON_FORMED), 1)
	assert_eq(_count(_place([FOREST], Vector2i(-3, 0)), KIND.BURGEON_FORMED), 0)
	board.remove(board.tile_at(Vector2i(1, 0)))
	assert_eq(_count(_place([FOREST], Vector2i(0, 3)), KIND.BURGEON_FORMED), 0)
	assert_eq(_count(_place([FOREST], Vector2i(1, 0)), KIND.BURGEON_FORMED), 1)


func test_placing_on_blight_cleanses_it() -> void:
	board = ParadeBoard.new(3, [Vector2i(2, 0)] as Array[Vector2i])
	cascade = RuleCascade.new(board)
	assert_eq(_hexes_of(_place([FOREST], Vector2i(2, 0)), KIND.CLEANSED), [Vector2i(2, 0)])
	assert_false(board.is_blighted(Vector2i(2, 0)))


func test_the_blight_starts_a_cascade() -> void:
	board = (load(ParadeGround.FIRST_PATH) as ParadeGround).board()
	cascade = RuleCascade.new(board)
	_place([FOREST], Vector2i(-1, 0), {"front_trigger": _trigger(BlightTrigger.new())})
	var log := cascade.step_blight(2)
	assert_eq(_hexes_of(log, KIND.BLIGHTED), [Vector2i(-2, 0), Vector2i(-2, 2)])
	assert_eq(_hexes_of(log, KIND.FLIPPED), [Vector2i(-1, 0)])


func test_a_blessed_tile_reaches_further_on_both_faces() -> void:
	board.leave_blessing(Vector2i.ZERO)
	var parts := {
		"front": _effect(ProjectAction.new()),
		"back": _effect(ProjectAction.new()),
		"front_trigger": _trigger(PlacedTrigger.new()),
	}
	_place([FOREST], Vector2i.ZERO, parts)
	assert_false(board.has_blessing(Vector2i.ZERO))
	assert_has(board.domains_on(Vector2i(2, 0)), FOREST)
	_place([FLAME], Vector2i(-1, 0))
	assert_false(board.tile_at(Vector2i.ZERO).front_up)
	assert_has(board.domains_on(Vector2i(2, 0)), FOREST)


func test_a_blessing_never_widens_a_trigger() -> void:
	board.leave_blessing(Vector2i.ZERO)
	_place([FOREST], Vector2i.ZERO, {"front_trigger": _trigger(PlacedTrigger.new())})
	_place([FOREST], Vector2i(2, 0))
	assert_eq(board.tile_at(Vector2i.ZERO).flips, 0)


func test_a_bless_lustre_leaves_a_counter() -> void:
	var parts := _flips_on_placement()
	parts["lustre"] = _effect(BlessAction.new())
	_place([FOREST], Vector2i.ZERO, parts)
	_place([FOREST], Vector2i(1, 0))
	var log := _place([FOREST], Vector2i(-1, 0))
	assert_eq(_kinds(log).slice(-2), [KIND.RETURNED, KIND.BLESSED])
	assert_true(board.has_blessing(Vector2i.ZERO))


func test_a_manifest_zone_outlives_its_tile() -> void:
	var lustre := Lustre.new()
	lustre.ability = _effect(ManifestAction.new())
	lustre.spirit = SpiritDefinition.new()
	lustre.spirit.domain = FLAME
	var parts := _flips_on_placement()
	parts["lustre"] = lustre
	var log := _place([FOREST], Vector2i.ZERO, parts)
	assert_eq(_count(log, KIND.MANIFESTED), 1)
	_place([FOREST], Vector2i(1, 0))
	_place([FOREST], Vector2i(-1, 0))
	assert_null(board.tile_at(Vector2i.ZERO))
	assert_has(board.domains_on(Vector2i(0, 1)), FLAME)


func test_each_event_is_signalled_as_it_happens() -> void:
	var heard: Array[PageantEvent] = []
	cascade.recorded.connect(func(event: PageantEvent) -> void: heard.append(event))
	var log := _place([FOREST], Vector2i.ZERO, {"front": _flipper()})
	assert_eq(heard, log)
