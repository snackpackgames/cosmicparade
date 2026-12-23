extends GutTest
## The Game root: it keeps the realm out of the tree while a parade runs, and brings it back whole.
## https://github.com/snackpackgames/cosmicparade/issues/350

const GAME_SCENE := preload("res://ui/game/game.tscn")
const STOOL := preload("res://data/realm/furniture/mushroom_stool.tres")


func _game(autofreed := true) -> Game:
	var game: Game = GAME_SCENE.instantiate()
	game.fade_seconds = 0.0
	if autofreed:
		add_child_autofree(game)
	else:
		add_child(game)
	await wait_frames(1)
	game.realm.board.mooring_node().sail_seconds = 0.0
	_ready_bag(game.realm)
	return game


# A travelling bag of twelve listed tiles, three copies of each of four base tiles.
func _ready_bag(realm: Realm) -> void:
	var roster: TileRoster = Realm.TILE_ROSTER
	var bases: Array[Tile] = []
	for clay in roster.clays:
		for glaze in roster.glazes:
			bases.append(Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION))
	var bag := realm.cabinet.new_bag()
	bag.bag_name = "Travelling bag"
	for index in 4:
		realm.cabinet.add(bases[index], 3)
		for copy in 3:
			realm.cabinet.add_to_bag(bag, bases[index])
	assert_eq(realm.cabinet.mark_travel(bag), "")


func _place(realm: Realm, definition: PieceDefinition, hexes: Array[Vector2i]) -> BoardPiece:
	var piece := BoardPiece.create(definition, realm.state)
	piece.set_pose(0, hexes)
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	return piece


func _press(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


# Three adherents and two of the first clay.
func _result() -> PageantResult:
	var adherents := RewardFace.new()
	adherents.kind = RewardFace.Kind.ADHERENTS
	adherents.amount = 3
	var clay := RewardFace.new()
	clay.kind = RewardFace.Kind.CLAY
	clay.amount = 2
	var result := PageantResult.new()
	result.outcome = PageantResult.Outcome.WITHDREW
	result.dice = [
		RewardDie.new(adherents), RewardDie.new(clay, Realm.TILE_ROSTER.clays[0])
	] as Array[RewardDie]
	return result


func test_sailing_out_swaps_the_scenes() -> void:
	var game := await _game()
	var realm := game.realm
	var snapshot := realm.cabinet.snapshot()
	await game.sail_out()
	assert_not_null(game.parade)
	assert_true(game.parade.is_inside_tree())
	assert_eq(game.parade.pageant.bags.size(), snapshot.size())
	assert_eq(game.parade.pageant.bags[0].bag_name, snapshot[0].bag_name)
	assert_eq(game.parade.pageant.bags[0].tiles.size(), snapshot[0].tiles.size())
	assert_true(is_instance_valid(realm))
	assert_false(realm.is_inside_tree())
	assert_eq(game.realm, realm)


func test_the_realm_comes_back_whole() -> void:
	var game := await _game()
	var realm := game.realm
	var stool := _place(realm, STOOL, [Vector2i(1, 0)] as Array[Vector2i])
	var clay: Clay = Realm.TILE_ROSTER.clays[0]
	assert_true(realm.stock.take(clay))
	var clay_before := realm.stock.count(clay)
	var adherents_before := realm.balance.adherents
	await game.sail_out()
	await game.sail_home(_result())
	assert_null(game.parade)
	assert_eq(game.realm, realm)
	assert_true(realm.is_inside_tree())
	assert_true(stool.is_inside_tree())
	assert_true(realm.state.placements.has(stool))
	assert_eq(realm.stock.count(clay), clay_before + 2)
	assert_eq(realm.balance.adherents, adherents_before + 3)
	assert_eq(game.get_viewport().get_camera_3d(), realm.camera)
	realm._unhandled_input(_press(&"realm_inventory"))
	assert_true(realm.inventory.is_menu_open())


func test_quitting_mid_pageant_frees_the_realm() -> void:
	var game := await _game(false)
	var realm := game.realm
	await game.sail_out()
	game.free()
	assert_false(is_instance_valid(realm))


func _parades(game: Game) -> int:
	var count := 0
	for child in game.get_children():
		if child is Parade:
			count += 1
	return count


func test_set_sail_twice_in_one_frame_makes_one_parade() -> void:
	var game := await _game()
	game.realm.sail_requested.emit()
	game.realm.sail_requested.emit()
	await wait_frames(2)
	assert_eq(_parades(game), 1)


func test_sail_home_twice_pays_once_and_passes_one_parade() -> void:
	var game := await _game()
	var realm := game.realm
	var passed := [0]
	realm.parade_passed.connect(func() -> void: passed[0] += 1)
	var adherents_before := realm.balance.adherents
	await game.sail_out()
	var result := _result()
	var parade := game.parade
	parade.finished.emit(result)
	parade.finished.emit(result)
	await wait_frames(2)
	assert_eq(passed[0], 1)
	assert_eq(realm.balance.adherents, adherents_before + 3)


func test_the_ship_is_at_its_berth_when_the_rewards_land() -> void:
	var game := await _game()
	var realm := game.realm
	var mooring := realm.board.mooring_node()
	mooring.sail_seconds = 0.05
	var berth := mooring.ship().position
	var at_landing := []
	realm.parade_passed.connect(
		func() -> void: at_landing.append(mooring.ship().position.distance_to(berth))
	)
	realm.sail_requested.emit()
	await wait_until(func() -> bool: return game.parade != null, 2.0)
	assert_ne(mooring.ship().position, berth, "the ship sailed away")
	game.parade.finished.emit(_result())
	await wait_until(func() -> bool: return not realm.sailing, 2.0)
	assert_eq(at_landing.size(), 1)
	assert_almost_eq(at_landing[0], 0.0, 0.001)


func test_the_realm_is_sailing_from_the_request_until_the_card_opens() -> void:
	var game := await _game()
	var realm := game.realm
	realm.board.mooring_node().sail_seconds = 0.05
	var sailing_at_landing := []
	realm.parade_passed.connect(func() -> void: sailing_at_landing.append(realm.sailing))
	realm.sail_requested.emit()
	assert_true(realm.sailing, "from the request")
	await wait_until(func() -> bool: return game.parade != null, 2.0)
	assert_true(realm.sailing, "while the parade runs")
	game.parade.finished.emit(_result())
	await wait_until(func() -> bool: return not realm.sailing, 2.0)
	assert_eq(sailing_at_landing, [true])
	assert_false(realm.sailing)
	assert_true(realm.away_card.is_open())
