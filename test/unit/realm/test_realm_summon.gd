extends GutTest
## Summon at the Altar: the ring's refusals, the picker, and what a summon does to the realm.
## https://github.com/snackpackgames/cosmicparade/issues/278

const REALM_SCENE := preload("res://realm/realm.tscn")
const WEST := Vector2i(-2, 0)


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func _warden(realm: Realm) -> SpiritRecord:
	return realm.circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))


func _fed_shrine(realm: Realm, hex: Vector2i) -> BoardPiece:
	var piece := BoardPiece.create(realm.STOCK_SHRINE, realm.state)
	piece.set_pose(0, [hex] as Array[Vector2i])
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	piece.vessel().accept_offering(load("res://data/realm/fruit/moss_plum.tres"))
	return piece


# The Warden met at a shrine, then left when its fruit was pulled: met, away, no node.
func _meet_and_lose_the_warden(realm: Realm) -> void:
	var shrine := _fed_shrine(realm, WEST)
	realm.pass_parade()
	shrine.vessel().empty()
	realm.pass_parade()
	assert_eq(_warden(realm).state, SpiritRecord.State.AWAY)


func _ring_button(realm: Realm, label: String) -> Button:
	for child in realm.action_ring.get_children():
		if child is Button and child.text == label:
			return child
	return null


func _open_altar_ring(realm: Realm) -> void:
	realm.cursor.aim_at(realm.state.altar_hexes()[0])
	assert_true(realm.open_ring_under_cursor())


func _summon_through_ring(realm: Realm, record: SpiritRecord) -> void:
	_open_altar_ring(realm)
	_ring_button(realm, "Summon").pressed.emit()
	assert_true(realm.summon_picker.is_open())
	realm.summon_picker.summon_button(record).pressed.emit()


func test_summon_on_the_ring_is_refused_until_a_spirit_is_met() -> void:
	var realm := await _realm()
	_open_altar_ring(realm)
	var summon := _ring_button(realm, "Summon")
	assert_true(summon.disabled)
	assert_eq(summon.tooltip_text, "No spirits met yet")
	realm.action_ring.close()
	_meet_and_lose_the_warden(realm)
	realm.spirit_stock.arrangements = 0
	_open_altar_ring(realm)
	summon = _ring_button(realm, "Summon")
	assert_true(summon.disabled)
	assert_eq(summon.tooltip_text, "No flower arrangement")


func test_summoning_calls_the_spirit_to_the_altar() -> void:
	var realm := await _realm()
	_meet_and_lose_the_warden(realm)
	assert_eq(realm.spirit_stock.arrangements, 2)
	_summon_through_ring(realm, _warden(realm))
	assert_false(realm.summon_picker.is_open())
	assert_eq(_warden(realm).state, SpiritRecord.State.SUMMONED)
	assert_eq(realm.spirit_stock.arrangements, 1)
	var spirit := realm.spirit_layer.spirit_for(_warden(realm))
	assert_not_null(spirit)
	assert_has(realm.state.altar_hexes(), spirit.hex())
	assert_eq(spirit.tag_text(), "✦ Moss Warden · 3")


func test_a_summoned_spirit_projects_from_the_altar_at_reach_2() -> void:
	var realm := await _realm()
	_meet_and_lose_the_warden(realm)
	realm.summon(_warden(realm))
	assert_eq(realm.state.boon_zones.size(), 1)
	assert_eq(
		realm.state.boon_zones[0].coordinates(),
		InfluenceZone.project(Domain.Kind.FOREST, realm.state.altar_hexes(), 2).coordinates()
	)


func test_summoning_a_visitor_keeps_its_node() -> void:
	var realm := await _realm()
	_fed_shrine(realm, WEST)
	realm.pass_parade()
	var spirit := realm.spirit_layer.spirit_for(_warden(realm))
	realm.summon(_warden(realm))
	assert_eq(realm.spirit_layer.spirit_for(_warden(realm)), spirit)
	assert_eq(spirit.tag_text(), "✦ Moss Warden · 3")
	assert_eq(
		realm.state.boon_zones[0].coordinates(),
		InfluenceZone.project(Domain.Kind.FOREST, realm.state.altar_hexes(), 2).coordinates(),
		"its boon now reaches from the Altar"
	)


func test_an_already_summoned_spirit_is_shown_but_refused() -> void:
	var realm := await _realm()
	_meet_and_lose_the_warden(realm)
	realm.summon(_warden(realm))
	_open_altar_ring(realm)
	_ring_button(realm, "Summon").pressed.emit()
	var button := realm.summon_picker.summon_button(_warden(realm))
	assert_not_null(button)
	assert_true(button.disabled)
	assert_eq(button.tooltip_text, "Already summoned")


func test_the_picker_blocks_the_realm() -> void:
	var realm := await _realm()
	_meet_and_lose_the_warden(realm)
	_open_altar_ring(realm)
	_ring_button(realm, "Summon").pressed.emit()
	assert_true(realm.is_modal_open())
	realm.summon_picker.close()
	assert_false(realm.is_modal_open())


func test_lustring_at_the_workbench_spends_the_summoned_spirit() -> void:
	var realm := await _realm()
	_meet_and_lose_the_warden(realm)
	realm.summon(_warden(realm))
	var tile := Tile.create(
		realm.TILE_ROSTER.clays[0], realm.TILE_ROSTER.glazes[0], Atmosphere.Kind.OXIDATION
	)
	realm.cabinet.add(tile)
	_open_altar_ring(realm)
	_ring_button(realm, "Lustre").pressed.emit()
	var bench := realm.workbench.lustre_bench()
	assert_not_null(bench.spirit_button(_warden(realm)))
	bench.select(tile, realm.circle.lustres_of(_warden(realm))[0])
	assert_not_null(bench.lustre())
	assert_eq(_warden(realm).lustres_used, 1)
