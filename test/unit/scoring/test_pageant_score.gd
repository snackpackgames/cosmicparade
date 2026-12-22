extends GutTest

const KIND := PageantEvent.Kind

var board: ParadeBoard


func before_each() -> void:
	board = ParadeBoard.new(3, [] as Array[Vector2i])


func _structure(kind: Structure.Kind) -> Structure:
	var structure := Structure.new()
	structure.kind = kind
	return structure


func _demand(kind: Structure.Kind, points: int) -> Demand:
	var demand := Demand.new()
	demand.structure = _structure(kind)
	demand.points = points
	return demand


func _objective(kind: Structure.Kind, count: int) -> Objective:
	var objective := Objective.new()
	objective.structure = _structure(kind)
	objective.count = count
	objective.objective_text = "Test objective"
	return objective


func _square() -> ParadeShape:
	for shape in board.shapes:
		if not shape.is_triangle():
			return shape
	return null


func _meld_formed() -> PageantEvent:
	var event := PageantEvent.of(KIND.MELD_FORMED, Vector2i(1, 0))
	event.shape = _square()
	return event


func _cascade_flip() -> PageantEvent:
	var event := PageantEvent.of(KIND.FLIPPED)
	event.by_effect = true
	return event


func _kinds(events: Array[PageantEvent]) -> Array:
	return events.map(func(event: PageantEvent) -> KIND: return event.kind)


func test_a_demand_pays_on_each_new_instance() -> void:
	var meld := _demand(Structure.Kind.MELD, 2)
	var score := PageantScore.new([meld] as Array[Demand])
	var paid := score.hear(_meld_formed(), board)
	assert_eq(_kinds(paid), [KIND.PAID])
	assert_eq(paid[0].text, "Meld")
	assert_eq(paid[0].amount, 2)
	assert_eq(paid[0].hex, Vector2i(1, 0))
	assert_eq(paid[0].shape, _square())
	score.hear(_meld_formed(), board)
	assert_eq(score.points, 4)
	assert_eq(score.times_paid(meld), 2)


func test_an_unasked_structure_pays_nothing() -> void:
	var score := PageantScore.new([_demand(Structure.Kind.BURGEON, 2)] as Array[Demand])
	assert_eq(score.hear(_meld_formed(), board), [] as Array[PageantEvent])
	assert_eq(score.points, 0)


func test_the_cascade_objective_counts_within_one_cascade() -> void:
	var score := PageantScore.new([] as Array[Demand])
	score.objective = _objective(Structure.Kind.CASCADE, 3)
	score.begin_cascade()
	score.hear(_cascade_flip(), board)
	score.hear(_cascade_flip(), board)
	score.begin_cascade()
	score.hear(_cascade_flip(), board)
	assert_false(score.objective_met)
	score.begin_cascade()
	var heard: Array = []
	for i in 4:
		heard.append_array(_kinds(score.hear(_cascade_flip(), board)))
	assert_true(score.objective_met)
	assert_eq(heard.count(KIND.OBJECTIVE_MET), 1)


func test_a_met_objective_stays_met() -> void:
	var score := PageantScore.new([] as Array[Demand])
	score.objective = _objective(Structure.Kind.BURGEON_STACK, 1)
	var tiles: Array[PlacedTile] = []
	for hex in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		tiles.append(PlacedTile.create(ParadeTestTiles.tile([Domain.Kind.FOREST]), hex))
		board.put(tiles.back())
	var met := score.hear(PageantEvent.of(KIND.PLACED), board)
	assert_eq(_kinds(met), [KIND.OBJECTIVE_MET])
	assert_eq(met[0].text, "Test objective")
	board.remove(tiles[0])
	assert_eq(score.hear(PageantEvent.of(KIND.PLACED), board), [] as Array[PageantEvent])
	assert_true(score.objective_met)
