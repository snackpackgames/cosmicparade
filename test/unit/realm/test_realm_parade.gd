extends GutTest
## A parade passing in the realm: one ordered call moves spirits, spends offerings and lays boons
## on the board.
## https://github.com/snackpackgames/cosmicparade/issues/274

const REALM_SCENE := preload("res://realm/realm.tscn")
const WEST := Vector2i(-2, 0)


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func _moss_plum() -> Fruit:
	return load("res://data/realm/fruit/moss_plum.tres")


func _warden(realm: Realm) -> SpiritRecord:
	return realm.circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))


# A shrine standing on the board holding a Moss Plum, the way a commit and an offering leave one.
func _fed_shrine(realm: Realm, hex: Vector2i) -> BoardPiece:
	var piece := BoardPiece.create(realm.STOCK_SHRINE, realm.state)
	piece.set_pose(0, [hex] as Array[Vector2i])
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	piece.vessel().accept_offering(_moss_plum())
	return piece


func _press(realm: Realm, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	realm._unhandled_input(event)


func test_a_fed_shrine_meets_the_warden_on_the_next_parade() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	realm.pass_parade()
	assert_eq(_warden(realm).state, SpiritRecord.State.VISITING)


func test_the_warden_projects_its_boon_onto_the_board() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	realm.pass_parade()
	var counts := Elevation.zone_counts(WEST, realm.state.zones())
	assert_eq(counts.get(Domain.Kind.FOREST, 0), 2, "the shrine and the boon")
	assert_eq(realm.state.boon_zones.size(), 1)
	assert_eq(realm.board.zones.size(), realm.state.zones().size(), "the board sees the boon")


func test_an_offering_on_its_last_parade_still_holds_its_visitor() -> void:
	var realm := await _realm()
	var shrine := _fed_shrine(realm, WEST)
	for i in _moss_plum().lasts:
		realm.pass_parade()
	assert_false(shrine.vessel().holds_offering(), "a Moss Plum lasts three parades")
	assert_eq(_warden(realm).state, SpiritRecord.State.VISITING)
	realm.pass_parade()
	assert_eq(_warden(realm).state, SpiritRecord.State.AWAY)
	assert_eq(realm.spirit_stock.seeds(_moss_plum()), 1)
	assert_eq(realm.state.boon_zones.size(), 0, "an absent spirit projects nothing")


func test_nothing_moves_without_a_parade() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	for record in realm.circle.records:
		assert_eq(record.state, SpiritRecord.State.UNMET)
	assert_eq(realm.state.boon_zones.size(), 0)


func test_pass_parade_announces_itself() -> void:
	var realm := await _realm()
	watch_signals(realm)
	realm.pass_parade()
	assert_signal_emitted(realm, "parade_passed")


func test_the_debug_key_passes_a_parade() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	_press(realm, &"debug_pass_parade")
	assert_eq(_warden(realm).state, SpiritRecord.State.VISITING)


func test_refill_restores_fruit_gifts_and_arrangements() -> void:
	var realm := await _realm()
	var plum := _moss_plum()
	var gift: Gift = realm.SPIRIT_ROSTER.gifts[0]
	assert_eq(realm.FRUITS.size(), 2)
	assert_eq(realm.fruit_stock.whole(plum), realm.SPIRIT_RULES.starting_fruit)
	realm.fruit_stock.take_for_offer(plum)
	realm.spirit_stock.take_gift(gift)
	realm.spirit_stock.take_arrangement()
	realm.spirit_stock.add_seed(plum)
	_press(realm, &"debug_refill_stock")
	assert_eq(realm.fruit_stock.whole(plum), realm.SPIRIT_RULES.starting_fruit)
	assert_eq(realm.spirit_stock.gifts(gift), realm.SPIRIT_RULES.starting_gifts)
	assert_eq(realm.spirit_stock.arrangements, realm.SPIRIT_RULES.starting_arrangements)
	assert_eq(realm.spirit_stock.seeds(plum), 1, "seeds are earned, not refilled")


func test_coming_home_passes_one_parade_pays_and_opens_the_card() -> void:
	var realm := await _realm()
	var moss_loam: GameData = load("res://data/tiles/clay/moss_loam.tres")
	var before := realm.balance.adherents
	var held := realm.stock.count(moss_loam)
	var passes := [0]
	realm.parade_passed.connect(func() -> void: passes[0] += 1)
	realm.come_home(26, {moss_loam: 3} as Dictionary[GameData, int])
	assert_eq(passes[0], 1)
	assert_eq(realm.balance.adherents, before + 26)
	assert_eq(realm.stock.count(moss_loam), held + 3)
	assert_true(realm.away_card.is_open())
	assert_false(realm.is_modal_open())


func test_choosing_a_spirit_on_the_card_selects_it() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	realm.come_home(0, {} as Dictionary[GameData, int])
	var warden := _warden(realm)
	realm.away_card.spirit_chosen.emit(warden)
	assert_eq(realm.selected_spirit(), realm.spirit_layer.spirit_for(warden))
