extends GutTest
## What a parade reports having changed.
## https://github.com/snackpackgames/cosmicparade/issues/359

const REALM_SCENE := preload("res://realm/realm.tscn")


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


func test_a_quiet_pass_reports_nothing() -> void:
	var realm := await _realm()
	var report := realm.pass_parade()
	assert_eq(report.met.size(), 0)
	assert_eq(report.returned.size(), 0)
	assert_eq(report.departed.size(), 0)
	assert_eq(report.summons_ended.size(), 0)
	assert_eq(report.lapsed.size(), 0)


func test_a_first_visit_is_met_and_nothing_else() -> void:
	var realm := await _realm()
	_fed_shrine(realm, Vector2i(-2, 0))
	var report := realm.pass_parade()
	assert_eq(report.met, [_warden(realm)] as Array[SpiritRecord])
	assert_eq(report.departed.size(), 0)
	assert_eq(report.returned.size(), 0)


func test_a_lapsed_offering_is_listed_and_the_next_pass_departs_the_spirit() -> void:
	var realm := await _realm()
	var shrine := _fed_shrine(realm, Vector2i(-2, 0))
	var lapsed := ParadeReport.new()
	for _i in 10:
		lapsed = realm.pass_parade()
		if not lapsed.lapsed.is_empty():
			break
	assert_eq(lapsed.lapsed, [shrine] as Array[BoardPiece])
	var after := realm.pass_parade()
	assert_eq(after.departed, [_warden(realm)] as Array[SpiritRecord])
