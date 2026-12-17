class_name RealmDebugActions
extends RefCounted
## DEBUG ONLY. Every realm debug action and what it does, in one place: the debug keys and the
## debug menu's buttons both run them through `run`, so a key and its button never drift apart.
## Owned by the realm, which it drives only through the realm's own public verbs.
##
## Only in a debug build: `1` buys a wing Swell and hands the player the wing to site, `2` lifts
## the wing under the cursor, `3` cycles which figure a wing Swell will hand over, `4` lifts a
## placeholder stool from the Storeroom, `5` buys a ring Swell, `6` lifts a shrine from the
## Storeroom, `7` grants adherents, `8` empties the vessel of the shrine under the cursor, `9`
## lifts a Standing Stone, so Stone influence can exist, `0` refills the tile material stock, the
## fruit, gifts, arrangements and the Storeroom, `-` raises the selected spirit's bond one tier,
## `=` passes a parade and `]` opens or folds the moored ship's sails.
##
## They are on digits and not function keys because **F5 to F8 are the Godot editor's own run
## controls** — Play, Play Scene, Pause and Stop. This scene is reached with F6, so the editor is
## the normal way to launch it, and F8 stopped the running scene instead of lifting a stool. The
## rest of the row is no safer: F11 is the fullscreen toggle in most Linux window managers, which
## never passes it on. Every affordance is a declared InputMap action, which is what puts its
## binding under `test_project_settings.gd`.

## In key order: `1` to `0`, then `-`, `=` and `]`.
const ALL: Array[StringName] = [
	&"debug_begin_wing_swell", &"debug_lift_wing", &"debug_cycle_wing_figure",
	&"debug_lift_furniture", &"debug_take_ring", &"debug_lift_shrine",
	&"debug_grant_adherents", &"debug_empty_vessel", &"debug_lift_stone",
	&"debug_refill_stock", &"debug_raise_bond", &"debug_pass_parade", &"debug_toggle_sails",
]
## The tile actions work over an open modal, which is where their effect is seen; the rest do not.
const TILE: Array[StringName] = [&"debug_refill_stock", &"debug_raise_bond", &"debug_toggle_sails"]
## The actions that act on the hex under the cursor.
const CURSOR: Array[StringName] = [&"debug_lift_wing", &"debug_empty_vessel"]

var _realm: Realm
## Which wing figure the next debug Swell lays down; `debug_cycle_wing_figure` steps it.
var _wing_figure := 0


func _init(realm: Realm) -> void:
	_realm = realm


## Runs the first tile action (`tile`) or non-tile action the event presses. True when one ran.
func run_from_event(event: InputEvent, tile: bool) -> bool:
	for action: StringName in ALL:
		if TILE.has(action) == tile and event.is_action_pressed(action):
			return run(action)
	return false


## True when the action ran: false for anything that is not a debug action, and for a non-tile one
## while a modal is open, exactly as its key would be ignored.
func run(action: StringName) -> bool:
	if not ALL.has(action):
		return false
	if not TILE.has(action) and _realm.is_modal_open():
		return false
	match action:
		&"debug_begin_wing_swell":
			_realm.begin_wing_swell(Realm.WING_SHAPES[_wing_figure])
		&"debug_lift_wing":
			_realm.lift_wing_under_cursor()
		&"debug_cycle_wing_figure":
			_wing_figure = (_wing_figure + 1) % Realm.WING_SHAPES.size()
		&"debug_lift_furniture":
			_realm.lift_from_inventory(Realm.DEBUG_PIECE)
		&"debug_take_ring":
			_realm.take_ring()
		&"debug_lift_shrine":
			_realm.lift_from_inventory(Realm.STOCK_SHRINE)
		&"debug_grant_adherents":
			_realm.balance.grant(Swell.DEBUG_GRANT)
			_realm.refresh_readout()
		&"debug_empty_vessel":
			_realm.empty_vessel_under_cursor()
		&"debug_lift_stone":
			_realm.lift_from_inventory(Realm.STANDING_STONE)
		&"debug_refill_stock":
			_realm.refill_stock()
		&"debug_raise_bond":
			_realm.raise_bond()
		&"debug_pass_parade":
			_realm.pass_parade()
		&"debug_toggle_sails":
			_realm.toggle_sails()
	return true
