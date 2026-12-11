extends GutTest
## The realm's one debug dispatch: what a debug key does and what the debug menu's button for it
## does are the same call, under the same rule for an open modal.

const REALM_SCENE := preload("res://realm/realm.tscn")


func after_each() -> void:
	await wait_process_frames(1)


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func test_pass_parade_runs_from_the_dispatch() -> void:
	var realm := await _realm()
	watch_signals(realm)
	assert_true(realm.run_debug_action(&"debug_pass_parade"))
	assert_signal_emitted(realm, "parade_passed")


func test_grant_adherents_refreshes_the_balance() -> void:
	var realm := await _realm()
	var before := realm.balance.adherents
	assert_true(realm.run_debug_action(&"debug_grant_adherents"))
	assert_eq(realm.balance.adherents, before + Swell.DEBUG_GRANT)


func test_unknown_action_is_not_handled() -> void:
	var realm := await _realm()
	assert_false(realm.run_debug_action(&"realm_cancel"))


func test_a_non_tile_action_does_nothing_while_a_modal_is_open() -> void:
	var realm := await _realm()
	realm.open_roster()
	assert_true(realm.is_modal_open())
	watch_signals(realm)
	assert_false(realm.run_debug_action(&"debug_pass_parade"))
	assert_signal_not_emitted(realm, "parade_passed")


func test_a_tile_action_still_runs_while_a_modal_is_open() -> void:
	var realm := await _realm()
	realm.open_roster()
	assert_true(realm.run_debug_action(&"debug_toggle_sails"))


func test_every_debug_action_is_declared_in_the_input_map() -> void:
	for action: StringName in RealmDebugActions.ALL:
		assert_true(InputMap.has_action(action), "%s should be declared" % action)


func test_the_menu_is_shown_only_in_a_debug_build() -> void:
	var realm := await _realm()
	assert_eq(realm.debug_menu.visible, OS.is_debug_build())


func test_a_menu_button_runs_its_action() -> void:
	var realm := await _realm()
	watch_signals(realm)
	realm.debug_menu.action_button(&"debug_pass_parade").pressed.emit()
	assert_signal_emitted(realm, "parade_passed")


func test_the_menu_lists_every_debug_action() -> void:
	var realm := await _realm()
	for action: StringName in RealmDebugActions.ALL:
		assert_not_null(realm.debug_menu.action_button(action), "%s should have a button" % action)


# The HUD's screens (cabinet, roster, spirit card) are player-facing: they draw over the debug menu
# and take the clicks where the two overlap, never the other way round.
func test_the_menu_sits_under_the_hud() -> void:
	var realm := await _realm()
	var hud := realm.get_node("HUD") as CanvasLayer
	assert_lt(realm.debug_menu.layer, hud.layer)
