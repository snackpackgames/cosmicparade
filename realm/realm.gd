class_name Realm
extends Node3D
## Placeholder realm scene, reached with F6. Camera and lighting are stubs like the title
## screen's. One path runs the whole verb: the cursor's targeted hex goes to the carry, the carry
## announces what that target would do, and the board previews the ground it would make, valid
## or refused. Commit is the only write.
## https://github.com/snackpackgames/cosmicparade/issues/31
## https://github.com/snackpackgames/cosmicparade/issues/54
##
## DEBUG ONLY, and only in a debug build: `1` buys a wing Swell and hands the player the wing to
## site, `2` lifts the wing under the cursor, `3` cycles which figure a wing Swell will hand over,
## `4` lifts a placeholder stool from "inventory", `5` buys a ring Swell, `6` lifts a shrine from
## stock, `7` grants adherents, `8` empties the vessel of the shrine under the cursor, `9` lifts
## a Standing Stone, so Stone influence can exist, `0` refills the tile material stock and the
## fruit, gifts and arrangements, `-` raises the selected spirit's bond one tier, `=` passes a
## parade and `]` opens or folds the moored ship's sails.
##
## They are on digits and not function keys because **F5 to F8 are the Godot editor's own run
## controls** — Play, Play Scene, Pause and Stop. This scene is reached with F6, so the editor is
## the normal way to launch it, and F8 stopped the running scene instead of lifting a stool. The
## rest of the row is no safer: F11 is the fullscreen toggle in most Linux window managers, which
## never passes it on. Every affordance is a declared InputMap action, which is what puts its
## binding under `test_project_settings.gd`.
##
## All stand in for systems that do not exist yet (the inventory, adr/0011, how adherents are
## earned, and the parade that is the only clock), and `lift_from_inventory`, `take_ring`,
## `begin_wing_swell`, `lift_wing_under_cursor`, `lift_from_stock` and `empty_vessel_under_cursor`
## are the seams those will attach to.
## https://github.com/snackpackgames/cosmicparade/issues/85

signal piece_returned(piece: PieceDefinition)
## Emitted on lifting a piece whose requirements nothing on the realm satisfies. Not a refusal:
## the lift still happens.
## https://github.com/snackpackgames/cosmicparade/issues/62
signal nothing_satisfies(criteria: Array[PlacementCriterion])
## Emitted once a parade has passed and the board shows its boons.
## https://github.com/snackpackgames/cosmicparade/issues/274
signal parade_passed

const DEBUG_PIECE := preload("res://data/realm/furniture/mushroom_stool.tres")
const STANDING_STONE := preload("res://data/realm/furniture/standing_stone.tres")
const STOCK_SHRINE := preload("res://data/realm/shrine/plain_shrine.tres")
const ALTAR := preload("res://data/realm/altar/altar.tres")
## The Shipyard Mooring every realm starts with: its pier and the fixture that keeps it clear.
## https://github.com/snackpackgames/cosmicparade/issues/243
const PIER := preload("res://data/realm/wing_shape/mooring_pier.tres")
const MOORING_FIXTURE := preload("res://data/realm/mooring/mooring_fixture.tres")
const MOORING := preload("res://realm/board/mooring.tscn")
const NO_PARADE_YET := "No parade grounds charted yet"
const INFLUENCE_EFFECTS := preload("res://data/realm/influence_effect_table/board.tres")
## The four authored wing figures, in order. Which one a wing Swell hands the player is a debug
## choice in M1, and the price never depends on it: all four are 6 or 7 hexes.
## https://github.com/snackpackgames/cosmicparade/issues/53
const RING_LABELS := {
	&"summon": "Summon", &"fire": "Fire", &"lustre": "Lustre", &"carry": "Carry",
	&"parade": "Parade", &"bags": "Bags", &"move": "Move",
}
const NOT_AVAILABLE_YET := "Not available yet"
## What a shrine's ring reads when its vessel holds nothing, and why Pull out is refused.
## https://github.com/snackpackgames/cosmicparade/issues/275
const EMPTY_VESSEL := "Empty"
## The placeholder tile roster and bag rules the realm's tile state is built from.
## https://github.com/snackpackgames/cosmicparade/issues/240
const TILE_ROSTER := preload("res://data/tiles/tile_roster/placeholder.tres")
const BAG_RULES := preload("res://data/tiles/bag_rules/default.tres")
## The spirits that can come to this realm and the numbers that govern them.
## https://github.com/snackpackgames/cosmicparade/issues/274
const SPIRIT_ROSTER := preload("res://data/spirits/spirit_roster/placeholder.tres")
const SPIRIT_RULES := preload("res://data/spirits/spirit_rules/default.tres")
const FRUITS: Array[Fruit] = [
	preload("res://data/realm/fruit/moss_plum.tres"),
	preload("res://data/realm/fruit/ember_fig.tres"),
]
const WING_SHAPES: Array[WingShape] = [
	preload("res://data/realm/wing_shape/disc.tres"),
	preload("res://data/realm/wing_shape/rhombus.tres"),
	preload("res://data/realm/wing_shape/trapezoid.tres"),
	preload("res://data/realm/wing_shape/triangle.tres"),
]

var state := RealmState.new(RealmGeometry.new())
## The realm owns its wallet and the Swell that spends it; nothing global does.
## https://github.com/snackpackgames/cosmicparade/issues/76
var balance := AdherentBalance.new()
var swell := Swell.new(state, balance)
## Which influence reading layers are showing: session state only, and carrying never changes it.
## https://github.com/snackpackgames/cosmicparade/issues/195
var influence_layers := BoardMaterial.LAYERS_ALL
## The realm owns the tile state: the tiles the player has, the materials they hold, and the kiln
## that turns one into the other. Nothing global does.
## https://github.com/snackpackgames/cosmicparade/issues/240
var cabinet := Cabinet.new(BAG_RULES)
var stock := MaterialStock.starting(TILE_ROSTER)
var kiln := Kiln.new(TILE_ROSTER, stock, cabinet)
## The realm owns its spirits and what the player holds for them. Nothing global does.
## https://github.com/snackpackgames/cosmicparade/issues/274
var fruit_stock := FruitStock.starting(FRUITS, SPIRIT_RULES.starting_fruit)
var spirit_stock := SpiritStock.starting(SPIRIT_ROSTER, SPIRIT_RULES)
var circle := SpiritCircle.new(SPIRIT_ROSTER, SPIRIT_RULES, spirit_stock)
var spirit_ground: SpiritGround

# Every coordinate the preview has touched since the carry began, so ending it puts back
# exactly what it disturbed.
var _touched: Dictionary = {}
# The piece built for a lift from inventory, which a cancel frees.
var _inventory_piece: BoardPiece
# The wing in hand, kept because it is what knows which pieces it shook loose.
var _carried_wing: Wing
# A node built for this carry alone -- a piece from inventory or a wing just bought -- which a
# cancel frees, since nothing was placed.
var _built_for_carry: Node
# DEBUG ONLY: which of WING_SHAPES the next wing Swell hands over.
var _wing_figure := 0
# The ring's verbs by action: label, handler and an optional refusal callable. A verb a piece
# offers with no entry here, or with an invalid handler, shows disabled.
var _ring_actions: Dictionary = {}
# The piece whose ring is open, so a chosen verb is handed the piece it was chosen on.
var _ring_piece: BoardPiece
# Where the mouse last aimed the cursor, or null once the stick has aimed it since. When the camera
# moves under a resting mouse, the cursor is re-aimed from here so a click acts where it points.
var _mouse_point: Variant = null
var _last_camera_transform := Transform3D()
# The piece the workbench was opened on, so a fired tile flies from it.
var _workbench_piece: BoardPiece
# The shrine the fruit picker was opened on.
var _offer_piece: BoardPiece
var _spirits: SpiritScreens

@onready var board: RealmBoard = $RealmBoard
@onready var cursor: HexCursor = $HexCursor
@onready var carry: Carry = $Carry
@onready var pieces: Node3D = %Pieces
@onready var spirit_layer: SpiritLayer = %Spirits
@onready var camera_rig: RealmCamera = $RealmCamera
@onready var camera: Camera3D = camera_rig.camera()
@onready var requirements: RequirementList = %RequirementList
@onready var readout: DebugReadout = $DebugReadout
@onready var meld: MeldReadout = $MeldReadout
@onready var action_ring: ActionRing = %ActionRing
@onready var cabinet_indicator: CabinetIndicator = %CabinetIndicator
@onready var workbench: Workbench = %Workbench
@onready var cabinet_screen: CabinetScreen = %CabinetScreen
@onready var fruit_picker: FruitPicker = %FruitPicker
@onready var spirit_card: SpiritCard = %SpiritCard
@onready var summon_picker: SummonPicker = %SummonPicker
@onready var roster_screen: SpiritRosterScreen = %SpiritRosterScreen
@onready var spirits_button: Button = %SpiritsButton
@onready var flight_layer: Control = %FlightLayer


func _ready() -> void:
	spirit_ground = SpiritGround.new(board, state)
	readout.visible = OS.is_debug_build()
	meld.visible = OS.is_debug_build()
	pieces.add_child(state.place_altar(ALTAR))
	pieces.add_child(state.place_mooring(PIER, MOORING_FIXTURE))
	var mooring_node: Mooring = MOORING.instantiate()
	board.adopt_mooring(mooring_node)
	mooring_node.configure(state.geometry.mooring)
	board.effect_table = INFLUENCE_EFFECTS
	board.set_influence_layers(influence_layers)
	_lay_out_board()
	_spirits = SpiritScreens.new(
		circle, spirit_layer, spirit_card, summon_picker, roster_screen,
		spirit_ground, spirit_stock, SPIRIT_ROSTER
	)
	register_ring_action(
		&"summon", "Summon", _spirits.open_summon_picker, _spirits.summon_refusal
	)
	register_ring_action(&"fire", "Fire", _open_workbench.bind(&"fire"))
	register_ring_action(&"lustre", "Lustre", _open_workbench.bind(&"lustre"))
	register_ring_action(&"carry", "Carry", _carry_from_ring)
	register_ring_action(
		&"parade", "Parade", _no_parade_yet, func(_piece: BoardPiece) -> String: return NO_PARADE_YET
	)
	register_ring_action(&"offer", "Offer", _open_fruit_picker)
	register_ring_action(&"pull_out", "Pull out", pull_out_offering, _pull_out_refusal)
	register_ring_action(&"bags", "Bags", _open_cabinet_screen)
	register_ring_action(&"move", "Move", _move_from_ring)
	action_ring.chosen.connect(_on_ring_chosen)
	action_ring.closed.connect(_on_ring_closed)
	fruit_picker.chosen.connect(_on_fruit_chosen)
	fruit_picker.closed.connect(_on_fruit_picker_closed)
	summon_picker.chosen.connect(summon)
	spirits_button.pressed.connect(open_roster)
	cabinet.changed.connect(_on_cabinet_changed)
	workbench.fired.connect(_on_fired)
	cabinet_indicator.show_count(cabinet.total())
	carry.lifted.connect(_on_lifted)
	carry.aimed.connect(_on_aimed)
	carry.placed.connect(_on_placed.unbind(1))
	carry.cancelled.connect(_on_cancelled)
	cursor.targeted_hex_changed.connect(carry.aim)
	cursor.targeted_hex_changed.connect(_on_hex_targeted)
	_refresh_view()


## Registers what choosing `action` on a ring does. `handler` takes the piece; `refusal`, when
## valid, takes the piece too and returns "" or a reason, and is evaluated each time the ring opens.
func register_ring_action(
	action: StringName, label: String, handler: Callable, refusal: Callable = Callable()
) -> void:
	_ring_actions[action] = {"label": label, "handler": handler, "refusal": refusal}


func is_ring_open() -> bool:
	return action_ring.is_open()


## Opens the ring of the piece under the cursor. Does nothing, and returns false, while carrying,
## over an empty hex, or over a piece that offers no actions.
func open_ring_under_cursor() -> bool:
	if carry.is_carrying() or action_ring.is_open():
		return false
	var occupant := state.occupant_at(cursor.targeted_hex)
	if occupant == null or occupant.actions().is_empty():
		return false
	var entries: Array[ActionRingEntry] = []
	for action in occupant.actions():
		entries.append(_ring_entry(action, occupant))
	_ring_piece = occupant
	action_ring.open(
		camera.unproject_position(occupant.global_position), entries, _ring_caption(occupant)
	)
	return true


## Offers `fruit` at the shrine. A whole fruit goes in when one is held, otherwise the spare
## parades; a full shrine swaps, and its old offering goes back with the parades it had left. The
## ground follows at once, but spirits are judged only on a parade.
## https://github.com/snackpackgames/cosmicparade/issues/275
func offer(piece: BoardPiece, fruit: Fruit) -> void:
	var vessel := piece.vessel()
	if vessel == null or not fruit_stock.can_offer(fruit):
		return
	if vessel.holds_offering():
		fruit_stock.give_back(vessel.offering, vessel.parades_left)
	vessel.accept_offering(fruit, fruit_stock.take_for_offer(fruit))
	_redraw_after_offering()


## Gives the shrine's offering back with the parades it had left, and empties it.
func pull_out_offering(piece: BoardPiece) -> void:
	var vessel := piece.vessel()
	if vessel == null or not vessel.holds_offering():
		return
	fruit_stock.give_back(vessel.offering, vessel.parades_left)
	vessel.empty()
	_redraw_after_offering()


func lift_from_inventory(definition: PieceDefinition) -> void:
	if carry.is_carrying():
		return
	# A piece with no hexes: it stands nowhere until a commit gives it some, which is the whole
	# of "it came from stock" — the carry derives the rest from that. It is the ghost while held.
	# https://github.com/snackpackgames/cosmicparade/issues/127
	var piece := BoardPiece.create(definition, state)
	piece.carriable().grab_offset = piece.grab_offset_at(cursor.targeted_hex)
	pieces.add_child(piece)
	_inventory_piece = piece
	_built_for_carry = piece
	carry.lift(piece.carriable(), cursor.targeted_hex, -1)
	_announce_if_impossible(piece)


## Lifts a shrine from stock through the same inventory path as any piece. Inert when every
## shrine the player owns is already placed: capacity is the only limit, so nothing is conjured.
## https://github.com/snackpackgames/cosmicparade/issues/74
func lift_from_stock() -> void:
	if state.shrines_in_stock() <= 0:
		return
	lift_from_inventory(STOCK_SHRINE)


## Lifts the piece standing under the cursor, with the cursor's hex as the grab hex so the piece
## does not jump in the hand. The occupant it finds *is* the piece, so nothing is copied and
## whatever per-placement state it holds travels with it.
## https://github.com/snackpackgames/cosmicparade/issues/129
func lift_under_cursor() -> void:
	if carry.is_carrying():
		return
	var occupant := state.occupant_at(cursor.targeted_hex)
	if occupant == null or occupant.carriable() == null:
		return
	occupant.carriable().grab_offset = occupant.grab_offset_at(cursor.targeted_hex)
	_inventory_piece = null
	_touch_zone_of(occupant)
	carry.lift(occupant.carriable(), cursor.targeted_hex, occupant.orientation)
	_announce_if_impossible(occupant)


## Lifts the Mooring's pier with its fixture, grabbed at the cursor's hex, through the same carry a
## wing goes through. Inert while carrying and while the cursor is off the pier. The pier is a leaf,
## so nothing refuses the lift; only the siting rule can refuse where it lands.
## https://github.com/snackpackgames/cosmicparade/issues/243
func lift_mooring_under_cursor() -> void:
	if carry.is_carrying() or state.geometry.mooring_hexes().is_empty():
		return
	if not state.geometry.mooring_hexes().has(cursor.targeted_hex):
		return
	var mooring_node := board.mooring_node()
	carry.lift(
		mooring_node.begin_carry(state, cursor.targeted_hex),
		cursor.targeted_hex,
		state.geometry.mooring.steps
	)
	board.zones = state.zones()
	_lay_out_board()
	_rebuild_touched()
	_refresh_view()


## Hands the player a wing to site. A wing goes through the same carry furniture does, so there
## is no second verb here: only a different thing in hand. The wing is a node from the moment it
## is bought, and the node that lands is the one the board keeps.
## https://github.com/snackpackgames/cosmicparade/issues/54
func attach_wing(shape: WingShape) -> void:
	if carry.is_carrying():
		return
	_inventory_piece = null
	var wing := Wing.create_unattached(shape)
	board.add_child(wing)
	wing.attached.connect(_on_wing_attached, CONNECT_ONE_SHOT)
	_carried_wing = wing
	_built_for_carry = wing
	carry.lift(wing.begin_carry(state, -1, cursor.targeted_hex), cursor.targeted_hex, -1)


## Buys the next wing Swell, which is not instantaneous: the player chooses the figure and the
## place, so the purchase spans a carry. Inert when the next Swell is not a wing or the balance
## will not cover it — an unmet price stops the carry beginning, the same surface as any
## unavailable action, and never #62's refusal. The payment is wired to this one carry only, so
## placing furniture never debits, and it waits until the hexes have arrived: a cancel and a
## siting the geometry refuses both leave the balance and the tier untouched, with nothing to
## refund because nothing was taken.
## https://github.com/snackpackgames/cosmicparade/issues/76
func begin_wing_swell(shape: WingShape) -> void:
	if carry.is_carrying() or not swell.can_take_wing():
		return
	attach_wing(shape)
	if carry.is_carrying():
		carry.placed.connect(_on_wing_swell_sited, CONNECT_ONE_SHOT)


## Lifts the wing under the cursor, with its contents. Refused outright when the lift would leave
## the board in two patches, because wings chain and `adr/0001`'s rock is one object — and on the
## same refusal when the Altar is standing across the seam, since a straddling piece is handed
## back to the player and the Altar has nowhere to be handed back to. The recourse is to carry
## the Altar clear first, which is always available.
## https://github.com/snackpackgames/cosmicparade/issues/77
func lift_wing_under_cursor() -> void:
	if carry.is_carrying():
		return
	var index := state.geometry.wing_index_at(cursor.targeted_hex)
	if (index < 0 or not state.geometry.can_lift_wing(index)
			or state.altar_straddles_wing(index)):
		return
	var wing := state.geometry.wings[index]
	# What the wing is about to take away stops holding up ground, so the hexes its pieces
	# covered need rebuilding whether or not the wing lands back near them.
	for placement in state.placements_touching(wing.hexes()):
		_touch_zone_of(placement)
	_inventory_piece = null
	_carried_wing = board.wing_node(wing)
	carry.lift(
		_carried_wing.begin_carry(state, index, cursor.targeted_hex),
		cursor.targeted_hex,
		wing.steps
	)
	board.zones = state.zones()
	_lay_out_board()
	_rebuild_touched()


## Buys the next ring Swell and floods the new ground with the influence already spilling into
## it. Inert when it cannot be paid for or the board cannot grow.
## https://github.com/snackpackgames/cosmicparade/issues/59
func take_ring() -> void:
	var arrived := swell.take_ring()
	if arrived.is_empty():
		return
	board.zones = state.zones()
	# The rebuild below lays the posts against the new ground's depths; laying them here too
	# would stand them twice per Swell.
	_lay_out_board(false)
	board.rebuild(arrived)
	_refresh_view()


## DEBUG ONLY: empties the vessel of the shrine under the cursor. Inert anywhere else, and while
## a piece is in hand. A lapse cannot otherwise be observed in M1 at all — `adr/0009` makes the
## parade the only clock and parades are M5/M6 — so without this the behaviour #75 called the
## realm's most distinctive would ship with no way to see it by hand. The ground the offering
## raised drops at once and the shrine keeps standing, because criteria are never re-checked.
## https://github.com/snackpackgames/cosmicparade/issues/38
## https://github.com/snackpackgames/cosmicparade/issues/75
func empty_vessel_under_cursor() -> void:
	if carry.is_carrying():
		return
	var occupant := state.occupant_at(cursor.targeted_hex)
	if occupant == null or occupant.vessel() == null or not occupant.vessel().holds_offering():
		return
	var lapsed := occupant.zone()
	occupant.vessel().empty()
	board.zones = state.zones()
	board.rebuild(lapsed.coordinates())
	_refresh_view()


## DEBUG ONLY: every roster material goes back to its starting amount. Materials have no source
## until the pageant pays them out, so without this the stock runs dry and stays dry.
## https://github.com/snackpackgames/cosmicparade/issues/227
func refill_stock() -> void:
	stock.refill(TILE_ROSTER)
	fruit_stock.refill(FRUITS, SPIRIT_RULES.starting_fruit)
	spirit_stock.refill(SPIRIT_ROSTER, SPIRIT_RULES)
	workbench.refresh()


## One parade passes over the realm, in the tick's order: summons count down, every spirit is
## judged against the board as the player left it, offerings count down, and the boons that
## result are laid on the board. One ordered call and never a signal, because a signal's listeners
## have no guaranteed order. The `=` debug key fires it until the Parade action exists.
## https://github.com/snackpackgames/cosmicparade/issues/251
## https://github.com/snackpackgames/cosmicparade/issues/274
func pass_parade() -> void:
	circle.begin_parade()
	circle.judge(state.vessel_placements(), state.zones())
	state.count_down_offerings()
	refresh_boons()
	spirit_layer.sync(circle, spirit_ground, state.altar_hexes())
	_spirits.follow_sync()
	parade_passed.emit()


## Calls a met spirit to the Altar for its summon, burning one flower arrangement. Its boon reaches
## from the Altar at once, and a visitor's node walks on where it stood.
## https://github.com/snackpackgames/cosmicparade/issues/278
func summon(record: SpiritRecord) -> void:
	if circle.summon(record) != "":
		return
	refresh_boons()
	spirit_layer.sync(circle, spirit_ground, state.altar_hexes())
	_spirits.follow_sync()
	workbench.refresh()


## The present spirits' boons, set on the state and drawn on the board. Called on a tick or a
## summon and at no other time.
func refresh_boons() -> void:
	state.boon_zones = circle.boon_zones(state.altar_hexes())
	board.zones = state.zones()
	board.rebuild(state.geometry.hexes())
	_refresh_view()


## DEBUG ONLY: raises the selected, met spirit's bond one tier (`SpiritScreens.raise_bond`).
## https://github.com/snackpackgames/cosmicparade/issues/241
## https://github.com/snackpackgames/cosmicparade/issues/277
func raise_bond() -> void:
	_spirits.raise_bond()


## Docks the spirit's card and rings its feet.
## https://github.com/snackpackgames/cosmicparade/issues/277
func select_spirit(spirit: Spirit) -> void:
	_spirits.select(spirit)


func selected_spirit() -> Spirit:
	return _spirits.selected()


func deselect_spirit() -> void:
	_spirits.deselect()


## Selects the spirit the player is pointing at, before any ring or lift. Never mid-carry.
func select_spirit_at_cursor() -> bool:
	if carry.is_carrying():
		return false
	return _spirits.select_pointed(camera, _mouse_point, cursor.targeted_hex)


func outline_hint(record: SpiritRecord) -> String:
	return _spirits.outline_hint(record)


## Every spirit, met or not. Never mid-carry, as no screen opens mid-carry.
## https://github.com/snackpackgames/cosmicparade/issues/279
func open_roster() -> void:
	if not carry.is_carrying():
		_spirits.open_roster()


## DEBUG ONLY: opens the moored ship's solar sails, as a departure will, or folds them again. The
## Parade that departs for real is not built yet, so without this the sails are never seen.
## https://github.com/snackpackgames/cosmicparade/issues/288
func toggle_sails() -> void:
	var ship := board.mooring_node().ship()
	if ship.is_unfurled():
		ship.return_to_berth()
	else:
		ship.depart()


# Keys a modal screen owns (Q and E on the cabinet screen) must not also steer the camera. This
# runs before the rig's movers each frame only because the realm is their ancestor at the same
# `process_priority`; give the realm a priority and the first frame after a modal opens leaks.
func _process(_delta: float) -> void:
	camera_rig.input_enabled = not is_modal_open()
	_reaim_after_camera_moved()


## Whether the ring, the workbench, the cabinet screen, a picker or a spirit screen has the
## player's attention, so the realm leaves its own targeting, lift and rotate alone.
func is_modal_open() -> bool:
	return (
		is_ring_open()
		or workbench.is_open()
		or cabinet_screen.is_open()
		or fruit_picker.is_open()
		or _spirits.is_open()
	)


# The workbench reads the shrines as they stand now, every time it opens. The piece it was opened
# on is where fired tiles fly from.
func _open_workbench(piece: BoardPiece, tab: StringName) -> void:
	_workbench_piece = piece
	workbench.open(kiln, state.altar_reading(), tab, circle)


# One flight per firing call, however many tiles it made, from the Altar to the cabinet.
func _on_fired(tiles: Array[Tile]) -> void:
	if tiles.is_empty() or _workbench_piece == null:
		return
	TileFlight.launch(
		flight_layer,
		tiles[0],
		camera.unproject_position(_workbench_piece.global_position),
		cabinet_indicator.target_position(),
		cabinet_indicator.pulse
	)


func _on_cabinet_changed() -> void:
	cabinet_indicator.show_count(cabinet.total())


func _ring_entry(action: StringName, piece: BoardPiece) -> ActionRingEntry:
	var registered: Dictionary = _ring_actions.get(action, {})
	var label: String = registered.get("label", RING_LABELS.get(action, str(action)))
	var refusal := ""
	var refusal_callable: Callable = registered.get("refusal", Callable())
	if refusal_callable.is_valid():
		refusal = refusal_callable.call(piece)
	if refusal == "" and not registered.get("handler", Callable()).is_valid():
		refusal = NOT_AVAILABLE_YET
	return ActionRingEntry.make(action, label, refusal)


func _on_ring_chosen(action: StringName) -> void:
	var piece := _ring_piece
	_ring_piece = null
	var handler: Callable = _ring_actions.get(action, {}).get("handler", Callable())
	if piece != null and handler.is_valid():
		handler.call(piece)


func _on_ring_closed() -> void:
	_ring_piece = null


# What the piece holds, read through its vessel and never its type. No vessel, no caption.
func _ring_caption(piece: BoardPiece) -> String:
	var vessel := piece.vessel()
	if vessel == null:
		return ""
	if not vessel.holds_offering():
		return EMPTY_VESSEL
	var unit := "parade" if vessel.parades_left == 1 else "parades"
	return "%s · %d %s left" % [vessel.offering.fruit_name, vessel.parades_left, unit]


func _pull_out_refusal(piece: BoardPiece) -> String:
	var vessel := piece.vessel()
	if vessel == null or not vessel.holds_offering():
		return EMPTY_VESSEL
	return ""


# The shrine Offer was chosen on, kept while the picker is open so the choice lands there.
func _open_fruit_picker(piece: BoardPiece) -> void:
	_offer_piece = piece
	fruit_picker.open(fruit_stock, FRUITS)


func _on_fruit_chosen(fruit: Fruit) -> void:
	var piece := _offer_piece
	fruit_picker.close()
	_on_fruit_picker_closed()
	if piece != null:
		offer(piece, fruit)


func _on_fruit_picker_closed() -> void:
	_offer_piece = null


func _redraw_after_offering() -> void:
	board.zones = state.zones()
	board.rebuild(state.geometry.hexes())
	_refresh_view()


# Parade is M5's: the verb is offered so the ring reads the same now as it will then, and its
# refusal says why it can't be chosen yet.
func _no_parade_yet(_piece: BoardPiece) -> void:
	pass


# Bags opens the cabinet screen on its Bags tab.
func _open_cabinet_screen(_piece: BoardPiece) -> void:
	cabinet_screen.open(cabinet, TILE_ROSTER)


# Move is the Mooring's carry verb. The cursor is aimed at the pier first, as Carry does for a
# piece, so the grab hex is on it.
func _move_from_ring(piece: BoardPiece) -> void:
	if not piece.hexes.is_empty() and not piece.hexes.has(cursor.targeted_hex):
		cursor.aim_at(piece.hexes[0])
	lift_mooring_under_cursor()


# Carrying is the ring's verb for a piece that offers one, so the cursor is aimed at the piece
# first and the existing lift runs unchanged.
func _carry_from_ring(piece: BoardPiece) -> void:
	if not piece.hexes.is_empty() and not piece.hexes.has(cursor.targeted_hex):
		cursor.aim_at(piece.hexes[0])
	lift_under_cursor()


func _unhandled_input(event: InputEvent) -> void:
	# The tile debug keys work over the workbench, which is where their effect is seen.
	if OS.is_debug_build() and _tile_debug_input(event):
		return
	if is_modal_open():
		return
	# First, so a layer toggles mid-carry without the carry eating the key.
	if _toggle_influence_layer(event):
		return
	if event is InputEventMouseMotion:
		_mouse_point = event.position
		_aim_from_mouse()
	elif _is_target_press(event):
		_mouse_point = null
		cursor.step(Input.get_vector(
			"realm_target_left", "realm_target_right", "realm_target_forward", "realm_target_back"
		))
	elif event.is_action_pressed("realm_lift_or_place"):
		if carry.is_carrying():
			carry.place()
		elif not select_spirit_at_cursor() and not open_ring_under_cursor():
			lift_under_cursor()
	elif event.is_action_pressed("realm_cancel"):
		carry.cancel()
	elif event.is_action_pressed("realm_roster"):
		open_roster()
	elif event.is_action_pressed("realm_rotate"):
		if carry.is_carrying() or not _offers_ring_under_cursor():
			_rotate()
	elif OS.is_debug_build():
		_debug_input(event)


func _offers_ring_under_cursor() -> bool:
	var occupant := state.occupant_at(cursor.targeted_hex)
	return occupant != null and not occupant.actions().is_empty()


func _toggle_influence_layer(event: InputEvent) -> bool:
	var bit := 0
	if event.is_action_pressed("realm_toggle_glaze"):
		bit = BoardMaterial.LAYER_GLAZE
	elif event.is_action_pressed("realm_toggle_walls"):
		bit = BoardMaterial.LAYER_WALLS
	elif event.is_action_pressed("realm_toggle_seams"):
		bit = BoardMaterial.LAYER_SEAMS
	if bit == 0:
		return false
	influence_layers ^= bit
	board.set_influence_layers(influence_layers)
	return true


# DEBUG ONLY, in key order, `1` to `0`, then the parade on `=`. Every affordance is a declared
# InputMap action, which is what lets `test_project_settings.gd` pin its binding: the six that were
# raw keycodes had no test, and that is how they came to sit on the editor's own run controls
# unnoticed.
# https://github.com/snackpackgames/cosmicparade/issues/76
func _debug_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_begin_wing_swell"):
		begin_wing_swell(WING_SHAPES[_wing_figure])
	elif event.is_action_pressed("debug_lift_wing"):
		lift_wing_under_cursor()
	elif event.is_action_pressed("debug_cycle_wing_figure"):
		_wing_figure = (_wing_figure + 1) % WING_SHAPES.size()
	elif event.is_action_pressed("debug_lift_furniture"):
		lift_from_inventory(DEBUG_PIECE)
	elif event.is_action_pressed("debug_take_ring"):
		take_ring()
	elif event.is_action_pressed("debug_lift_shrine"):
		lift_from_stock()
	elif event.is_action_pressed("debug_grant_adherents"):
		balance.grant(Swell.DEBUG_GRANT)
		_refresh_readout()
	elif event.is_action_pressed("debug_empty_vessel"):
		empty_vessel_under_cursor()
	elif event.is_action_pressed("debug_lift_stone"):
		lift_from_inventory(STANDING_STONE)
	elif event.is_action_pressed("debug_pass_parade"):
		pass_parade()


# DEBUG ONLY: the tile keys, `0` and `-`, and the sails on `]`. True when the event was one.
func _tile_debug_input(event: InputEvent) -> bool:
	if event.is_action_pressed("debug_refill_stock"):
		refill_stock()
		return true
	if event.is_action_pressed("debug_raise_bond"):
		raise_bond()
		return true
	if event.is_action_pressed("debug_toggle_sails"):
		toggle_sails()
		return true
	return false


# Rotating while idle over a piece lifts it, turned one step. Furniture only, never a wing:
# every hex past radius 5 belongs to a wing, so a stray rotate would pick up the ground.
func _rotate() -> void:
	if not carry.is_carrying():
		lift_under_cursor()
	if carry.is_carrying():
		carry.rotate_once()


# A carry may be set down beside the board, where there is no hex to hit, so while carrying the
# pointer falls back to the ground plane; an idle cursor stays on the board.
func _aim_from_mouse() -> void:
	var hex: Variant = cursor.hex_under_pointer(camera, _mouse_point)
	if hex == null and carry.is_carrying():
		hex = cursor.hex_on_ground(camera, _mouse_point)
	if hex != null:
		cursor.aim_at(hex)


func _reaim_after_camera_moved() -> void:
	var now := camera.global_transform
	if now == _last_camera_transform:
		return
	_last_camera_transform = now
	if _mouse_point != null and not is_modal_open():
		_aim_from_mouse()


func _is_target_press(event: InputEvent) -> bool:
	for action in ["realm_target_left", "realm_target_right",
			"realm_target_forward", "realm_target_back"]:
		if event.is_action_pressed(action):
			return true
	return false


# The sweep is a function of the committed board, which cannot change during a carry, so it runs
# once on lift and not per frame. The piece is already detached, so a lifted piece's own hexes
# count as free.
func _announce_if_impossible(piece: BoardPiece) -> void:
	var survey := PlacementRules.survey(piece, state)
	if not survey.unsatisfiable.is_empty():
		nothing_satisfies.emit(survey.unsatisfiable)


func _on_lifted(carriable: Carriable) -> void:
	board.mark_refused([] as Array[Vector2i])
	requirements.show_requirements(carriable.describe_requirements())


# The thing in hand draws itself, ghost and spill; this composes the board around it.
func _on_aimed(hexes: Array[Vector2i], verdict: CarryVerdict) -> void:
	var zones := state.zones()
	var projector := _held_component(BoardPiece.PROJECTOR) as InfluenceProjector
	# A wing projects nothing, so there is no candidate zone to compose in: it is ground, and the
	# ground it would add is drawn on carry end.
	var candidate: InfluenceZone = null if projector == null else projector.zone_over(hexes)
	if candidate != null:
		_touch(candidate.coordinates())
		zones.append(candidate)
	board.zones = zones
	_rebuild_touched()
	_draw_pieces(zones)
	if verdict.allowed:
		board.mark_refused([] as Array[Vector2i])
		requirements.mark_failing([] as Array[CarryRequirement])
	else:
		board.mark_refused(verdict.failing_hexes)
		requirements.mark_failing(verdict.failing_requirements)
	_refresh_readout()


# What a wing shook loose goes back to the player and is no longer a piece on the board. The wing
# is told it has been taken, so it never holds the freed nodes.
#
# A wing bought for this carry that the board never adopted is freed rather than left under the
# board. `Carry` only places an allowed target, and the wing's verdict is the same `can_attach`
# that `attach` checks, so this should not happen; it is a guard, not a path a test can reach
# without contriving the geometry.
func _on_placed() -> void:
	var returned: Array[BoardPiece] = []
	var unadopted: Wing = null
	if _carried_wing != null:
		returned = _carried_wing.displaced.duplicate()
		_carried_wing.displaced.clear()
		if _built_for_carry == _carried_wing and _carried_wing.wing == null:
			unadopted = _carried_wing
	_on_carry_ended()
	if unadopted != null:
		unadopted.queue_free()
	for piece in returned:
		piece_returned.emit(piece.definition)
		piece.queue_free()


func _on_carry_ended() -> void:
	_inventory_piece = null
	_built_for_carry = null
	if _carried_wing != null:
		# A wing move changes the board's extent and takes its furniture with it, so every zone
		# may have moved; the spaces themselves are reconciled from the geometry.
		for placement in state.placements:
			_touch_zone_of(placement)
		_carried_wing = null
	board.zones = state.zones()
	_lay_out_board()
	_rebuild_touched()
	_touched.clear()
	board.mark_refused([] as Array[Vector2i])
	requirements.hide_requirements()
	_refresh_view()


# A node built for this carry alone was never placed, so it goes; a piece from inventory goes
# back to the player.
func _on_cancelled() -> void:
	_unwire_wing_swell()
	var returned: PieceDefinition = null
	if _inventory_piece != null:
		returned = _inventory_piece.definition
	var built := _built_for_carry
	_on_carry_ended()
	if built != null:
		built.queue_free()
	if returned != null:
		piece_returned.emit(returned)


# The board takes the node that was carried as the one that draws the wing it became.
func _on_wing_attached(placed: PlacedWing) -> void:
	board.adopt_wing(_carried_wing, placed)


# `Carry` emits `placed` only after a commit its verdict allowed, and the wing's hexes are on the
# board by the time this runs, so the debit follows the ground rather than preceding it. The
# connection is one-shot, so an abandoned purchase cannot charge for whatever is placed next.
func _on_wing_swell_sited(hexes: Array[Vector2i]) -> void:
	if not hexes.is_empty() and state.geometry.has_hex(hexes[0]):
		swell.complete_wing()


func _unwire_wing_swell() -> void:
	if carry.placed.is_connected(_on_wing_swell_sited):
		carry.placed.disconnect(_on_wing_swell_sited)


func _touch(coordinates: Array[Vector2i]) -> void:
	for hex in coordinates:
		_touched[hex] = true


# A piece that projects nothing, such as an empty shrine, has no ground to rebuild.
func _touch_zone_of(piece: BoardPiece) -> void:
	var zone := piece.zone()
	if zone != null:
		_touch(zone.coordinates())


# The board is a view of the layout rather than of the geometry: it is handed the core's hexes,
# the wings standing on it and the wing in hand, because which hexes arrived together is
# something only the layout can say, and the Mooring's pier while it is not in hand. No rule here
# learns that a hex is on a wing (`adr/0015`) -- the lists are passed straight through.
func _lay_out_board(lay_posts := true) -> void:
	var geometry := state.geometry
	board.set_layout(
		HexCoordinates.disc(Vector2i.ZERO, geometry.core_radius),
		geometry.wings,
		geometry.carried,
		null if geometry.mooring_in_hand else geometry.mooring,
		lay_posts
	)
	# The camera may roam as far as the board reaches, so every wing and the pier can be framed.
	camera_rig.bounds().radius = CameraBounds.radius_for(board.hexes())


func _rebuild_touched() -> void:
	var hexes: Array[Vector2i] = []
	hexes.assign(_touched.keys())
	board.rebuild(hexes)


func _refresh_view() -> void:
	_draw_pieces(state.zones())
	_refresh_readout()
	_refresh_meld()


func _on_hex_targeted(_hex: Vector2i) -> void:
	_refresh_meld()


# The probe reads committed zones, not the carry's candidate: it diagnoses the authored table
# against the board as it stands, and previewing what a carried piece would do is already
# `board.zones`' job. Silent outside a debug build, where the probe is hidden.
# https://github.com/snackpackgames/cosmicparade/issues/110
func _refresh_meld() -> void:
	if not OS.is_debug_build():
		return
	meld.refresh(cursor.targeted_hex, state.zones(), INFLUENCE_EFFECTS)


# Refreshed from the committed view and from every aim, so the numbers track a carry instead of
# waiting for it to land. Silent outside a debug build, where the readout is hidden.
# https://github.com/snackpackgames/cosmicparade/issues/85
func _refresh_readout() -> void:
	if not OS.is_debug_build():
		return
	readout.refresh(_reading_for_readout(), balance, swell)


# The committed reading, plus the vessel in hand when there is one. The reading is shrine zones
# only, so the candidate is filtered to things with a vessel — a carried piece of furniture never
# enters it, however close to the Altar it is aimed. The zone comes from the carried piece's own
# projector, asked of where it is aimed now, because what is in the vessel is per-placement state
# rather than anything the recipe knows; an empty vessel from stock projects nothing and so adds
# nothing.
# https://github.com/snackpackgames/cosmicparade/issues/75
# https://github.com/snackpackgames/cosmicparade/issues/79
# https://github.com/snackpackgames/cosmicparade/issues/129
func _reading_for_readout() -> AltarReading:
	var projector := _held_component(BoardPiece.PROJECTOR) as InfluenceProjector
	if projector == null or _held_component(BoardPiece.VESSEL) == null:
		return state.altar_reading()
	var aimed := carry.carriable.hexes_at(carry.target, carry.orientation)
	var carried_zone := projector.zone_over(aimed)
	if carried_zone == null:
		return state.altar_reading()
	var zones := state.shrine_zones()
	zones.append(carried_zone)
	return AltarReading.of(state.altar_hexes(), zones)


# One of the held thing's components, looked up by its fixed name on whatever owns the carriable,
# or null when nothing is held or the owner has no such component. A lookup by name, never a test
# of what the owner is (adr/0018).
func _held_component(component_name: StringName) -> Node:
	if not carry.is_carrying():
		return null
	return carry.carriable.get_parent().get_node_or_null(NodePath(component_name))


# Every piece on the board draws itself solid over these zones, and is adopted under `Pieces` if
# it was placed from outside. A piece that is neither on the board nor in hand -- one a wing
# lifted off for the carry -- draws nothing, as it stands nowhere.
func _draw_pieces(zones: Array[InfluenceZone]) -> void:
	for piece in state.placements:
		if piece.get_parent() != pieces:
			if piece.get_parent() != null:
				piece.get_parent().remove_child(piece)
			pieces.add_child(piece)
		piece.redraw(zones)
	var held: Node = carry.carriable.get_parent() if carry.is_carrying() else null
	for piece: BoardPiece in pieces.get_children():
		if piece != held and not state.placements.has(piece):
			piece.clear_drawing()
