extends GutTest
## The spirit roster: every spirit, met or not, with a met spirit's card and what it comes for.
## https://github.com/snackpackgames/cosmicparade/issues/279

const SCREEN_SCENE := preload("res://ui/spirit_roster/spirit_roster_screen.tscn")
const REALM_SCENE := preload("res://realm/realm.tscn")
const ROSTER := preload("res://data/spirits/spirit_roster/placeholder.tres")
const RULES := preload("res://data/spirits/spirit_rules/default.tres")
const SUN_DAISY := preload("res://data/spirits/gift/sun_daisy.tres")
const HINT := "Something waits past the north-west shrine."

var _stock: SpiritStock
var _circle: SpiritCircle


func before_each() -> void:
	_stock = SpiritStock.starting(ROSTER, RULES)
	_circle = SpiritCircle.new(ROSTER, RULES, _stock)


func _record(spirit_name: String) -> SpiritRecord:
	for record in _circle.records:
		if record.definition.spirit_name == spirit_name:
			return record
	return null


func _screen(hints: Dictionary = {}) -> SpiritRosterScreen:
	var screen: SpiritRosterScreen = add_child_autofree(SCREEN_SCENE.instantiate())
	await wait_frames(1)
	screen.open(_circle, _stock, ROSTER, hints)
	return screen


func _visiting_warden() -> SpiritRecord:
	var warden := _record("Moss Warden")
	warden.state = SpiritRecord.State.VISITING
	return warden


func _press(realm: Realm, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	realm._unhandled_input(event)


func test_every_spirit_is_listed_and_the_unmet_are_silhouettes() -> void:
	_visiting_warden()
	var screen := await _screen()
	assert_true(screen.is_open())
	assert_eq(screen.counter_text(), "1 of 3 met")
	assert_eq(screen.row_text(_record("Moss Warden")), "Moss Warden · Visiting · I")
	assert_eq(screen.row_text(_record("Ember Kit")), "?")
	screen.select(_record("Ember Kit"))
	assert_eq(screen.detail_lines(), PackedStringArray(["Not yet met"]))


func test_an_outline_row_and_its_hint() -> void:
	var owl := _record("Cairn Owl")
	owl.outline_shrine = autofree(
		BoardPiece.create(
			load("res://data/realm/shrine/plain_shrine.tres"), RealmState.new(RealmGeometry.new())
		)
	)
	var screen := await _screen({owl: HINT})
	assert_eq(screen.row_text(owl), "? · Waiting at a shrine")
	screen.select(owl)
	assert_eq(screen.detail_lines(), PackedStringArray([HINT]))


func test_a_met_spirit_shows_its_condition_lustres_and_boon() -> void:
	var warden := _visiting_warden()
	var screen := await _screen()
	screen.select(warden)
	var lines := screen.detail_lines()
	assert_has(lines, "Moss Warden")
	assert_has(lines, "Comes for: Moss Plum · Forest ≥ 1")
	assert_has(lines, "Lustres")
	assert_has(lines, "I  Sap glow")
	assert_has(lines, "II  Deep roots · locked")
	assert_has(lines, "III  Warden's grove · locked")
	assert_has(lines, "Boon: projects Forest")
	assert_has(lines, "Summon at the Altar · 1 arrangement")


func test_give_appears_only_while_present() -> void:
	var warden := _visiting_warden()
	var screen := await _screen()
	screen.select(warden)
	assert_not_null(screen.give_button(SUN_DAISY))
	warden.state = SpiritRecord.State.AWAY
	screen.select(warden)
	assert_null(screen.give_button(SUN_DAISY))
	assert_has(screen.detail_lines(), "Away")


func test_a_give_asks_for_the_record_and_gift() -> void:
	var warden := _visiting_warden()
	var screen := await _screen()
	screen.select(warden)
	watch_signals(screen)
	screen.give_button(SUN_DAISY).pressed.emit()
	assert_signal_emitted_with_parameters(screen, "give_requested", [warden, SUN_DAISY])


func test_cancel_closes_the_screen_not_just_its_card() -> void:
	var warden := _visiting_warden()
	var screen := await _screen()
	screen.select(warden)
	watch_signals(screen)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	screen._input(event)
	assert_false(screen.is_open())
	assert_signal_emitted(screen, "closed")


func test_giving_from_the_roster_raises_bond() -> void:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	var shrine := BoardPiece.create(realm.STOCK_SHRINE, realm.state)
	shrine.set_pose(0, [Vector2i(-2, 0)] as Array[Vector2i])
	realm.state.place(shrine)
	realm.pieces.add_child(shrine)
	shrine.vessel().accept_offering(load("res://data/realm/fruit/moss_plum.tres"))
	realm.pass_parade()
	var warden := realm.circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))
	realm.open_roster()
	realm.roster_screen.select(warden)
	realm.roster_screen.give_button(SUN_DAISY).pressed.emit()
	assert_eq(warden.bond, RULES.loved_points)
	assert_has(realm.roster_screen.detail_lines(), "♥ Sun Daisy")
	assert_true(realm.roster_screen.give_button(SUN_DAISY).disabled)


func test_the_roster_never_opens_mid_carry() -> void:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	realm.lift_from_inventory(Realm.STOCK_SHRINE)
	assert_true(realm.carry.is_carrying())
	_press(realm, &"realm_roster")
	assert_false(realm.roster_screen.is_open())
	realm.open_roster()
	assert_false(realm.roster_screen.is_open())


func test_the_hotkey_and_the_hud_button_open_it() -> void:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	_press(realm, &"realm_roster")
	assert_true(realm.roster_screen.is_open())
	assert_true(realm.is_modal_open())
	realm.roster_screen.close()
	assert_false(realm.is_modal_open())
	var button: Button = realm.get_node("%SpiritsButton")
	assert_eq(button.text, "Spirits")
	button.pressed.emit()
	assert_true(realm.roster_screen.is_open())
