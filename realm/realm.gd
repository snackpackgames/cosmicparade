class_name Realm
extends Node3D
## Placeholder realm scene, reached with F6. Camera and lighting are stubs like the title
## screen's. One path runs the whole verb: the cursor's targeted hex goes to the carry, the carry
## announces what that target would do, and the board previews the ground it would make, valid
## or refused. Commit is the only write.
## https://github.com/snackpackgames/cosmicparade/issues/31
## https://github.com/snackpackgames/cosmicparade/issues/54
##
## `lift_from_inventory` is the Inventory's way into a carry, through `pick_from_inventory`. The
## DEBUG ONLY keys are on `RealmDebugActions`. They stand in for systems not built yet, and
## `take_ring`, `begin_wing_swell`, `lift_wing_under_cursor` and `empty_vessel_under_cursor` are
## the seams those will attach to.
## https://github.com/snackpackgames/cosmicparade/issues/85

## Emitted once the Storeroom has counted a piece that came back off the board or out of a lift.
signal piece_returned(piece: PieceDefinition)
## Emitted on lifting a piece whose requirements nothing on the realm satisfies. Not a refusal:
## the lift still happens.
## https://github.com/snackpackgames/cosmicparade/issues/62
signal nothing_satisfies(criteria: Array[PlacementCriterion])
## Emitted once a parade has passed and the board shows its boons.
## https://github.com/snackpackgames/cosmicparade/issues/274
signal parade_passed
## Emitted when the player presses Set sail on the panel. The trip itself is the Game root's.
signal sail_requested

const STOCK_SHRINE := preload("res://data/realm/shrine/plain_shrine.tres")
const ALTAR := preload("res://data/realm/altar/altar.tres")
const STOREROOM_SET := preload("res://data/realm/storeroom_set/placeholder.tres")
const NONE_LEFT := "None left"
const SHRINE_CAPACITY_FULL := "Shrine capacity full (%d/%d)"
const SHRINES_STANDING := "%d/%d standing"
## The Shipyard Mooring every realm starts with: its pier and the fixture that keeps it clear.
## https://github.com/snackpackgames/cosmicparade/issues/243
const PIER := preload("res://data/realm/wing_shape/mooring_pier.tres")
const MOORING_FIXTURE := preload("res://data/realm/mooring/mooring_fixture.tres")
const MOORING := preload("res://realm/board/mooring.tscn")
const INFLUENCE_EFFECTS := preload("res://data/realm/influence_effect_table/board.tres")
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
## The four authored wing figures, in order. Which one a wing Swell hands the player is a debug
## choice in M1, and the price never depends on it: all four are 6 or 7 hexes.
## https://github.com/snackpackgames/cosmicparade/issues/53
const WING_SHAPES: Array[WingShape] = [
	preload("res://data/realm/wing_shape/disc.tres"),
	preload("res://data/realm/wing_shape/rhombus.tres"),
	preload("res://data/realm/wing_shape/trapezoid.tres"),
	preload("res://data/realm/wing_shape/triangle.tres"),
]

var state := RealmState.new(RealmGeometry.new())
## Whether the ship is away, which counts as modal. Whoever runs the departure sets it, and clears
## it when the ship is home.
var sailing := false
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
## The furniture and shrines the player owns but has not placed (#324); refill resets it.
var storeroom := Storeroom.starting(STOREROOM_SET)
var spirit_stock := SpiritStock.starting(SPIRIT_ROSTER, SPIRIT_RULES)
var circle := SpiritCircle.new(SPIRIT_ROSTER, SPIRIT_RULES, spirit_stock)
var spirit_ground: SpiritGround

# Every coordinate the preview has touched since the carry began, so ending it puts back
# exactly what it disturbed.
var _touched: Dictionary = {}
# The piece built for a lift from inventory, which a cancel frees.
var _inventory_piece: BoardPiece
# The piece in hand, from the board or the Storeroom: what a stow puts away. Null for a wing and
# the Mooring.
var _held_piece: BoardPiece
# The wing in hand, kept because it is what knows which pieces it shook loose.
var _carried_wing: Wing
# A node built for this carry alone -- a piece from inventory or a wing just bought -- which a
# cancel frees, since nothing was placed.
var _built_for_carry: Node
# DEBUG ONLY: which of WING_SHAPES the next wing Swell hands over.
var _debug_actions := RealmDebugActions.new(self)
# Where the mouse last aimed the cursor, or null once the stick has aimed it since. When the camera
# moves under a resting mouse, the cursor is re-aimed from here so a click acts where it points.
var _mouse_point: Variant = null
var _last_camera_transform := Transform3D()
# The piece the workbench was opened on, so a fired tile flies from it.
var _workbench_piece: BoardPiece
var _spirits: SpiritScreens
var _ring: RealmRing
var _offerings: ShrineOfferings

@onready var board: RealmBoard = $RealmBoard
@onready var cursor: HexCursor = $HexCursor
@onready var carry: Carry = $Carry
@onready var pieces: Node3D = %Pieces
@onready var spirit_layer: SpiritLayer = %Spirits
@onready var camera_rig: RealmCamera = $RealmCamera
@onready var camera: Camera3D = camera_rig.camera()
@onready var requirements: RequirementList = %RequirementList
@onready var debug_menu: DebugMenu = $DebugMenu
@onready var readout: DebugReadout = debug_menu.readout
@onready var meld: MeldReadout = debug_menu.meld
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
@onready var inventory: Inventory = %Inventory
@onready var away_card: AwayCard = %AwayCard
@onready var sail_panel: SailPanel = %SailPanel
@onready var parade_button: Button = %ParadeButton


func _ready() -> void:
	spirit_ground = SpiritGround.new(board, state)
	_set_up_debug_menu()
	pieces.add_child(state.place_altar(ALTAR))
	pieces.add_child(state.place_mooring(PIER, MOORING_FIXTURE))
	var mooring_node: Mooring = MOORING.instantiate()
	board.adopt_mooring(mooring_node)
	mooring_node.configure(state.geometry.mooring)
	board.effect_table = INFLUENCE_EFFECTS
	board.set_influence_layers(influence_layers)
	_lay_out_board()
	away_card.spirit_chosen.connect(_on_away_card_spirit_chosen)
	_spirits = SpiritScreens.new(
		circle, spirit_layer, spirit_card, summon_picker, roster_screen,
		spirit_ground, spirit_stock, SPIRIT_ROSTER
	)
	_ring = RealmRing.new(action_ring)
	_offerings = ShrineOfferings.new(fruit_stock, FRUITS, fruit_picker, _redraw_after_offering)
	register_ring_action(
		&"summon", "Summon", _spirits.open_summon_picker, _spirits.summon_refusal
	)
	register_ring_action(&"fire", "Fire", _open_workbench.bind(&"fire"))
	register_ring_action(&"lustre", "Lustre", _open_workbench.bind(&"lustre"))
	register_ring_action(&"carry", "Carry", _carry_from_ring)
	register_ring_action(&"parade", "Parade", _open_sail_panel_from_ring)
	register_ring_action(&"offer", "Offer", _offerings.open_picker)
	register_ring_action(&"pull_out", "Pull out", pull_out_offering, _offerings.pull_out_refusal)
	register_ring_action(&"bags", "Bags", _open_cabinet_screen)
	register_ring_action(&"move", "Move", _move_from_ring)
	summon_picker.chosen.connect(summon)
	spirits_button.pressed.connect(open_roster)
	parade_button.pressed.connect(open_sail_panel)
	sail_panel.set_sail.connect(sail_requested.emit)
	inventory.bind(storeroom, lift_refusal, standing_text)
	inventory.lift_requested.connect(pick_from_inventory)
	cabinet.changed.connect(_on_cabinet_changed)
	workbench.fired.connect(_on_fired)
	cabinet_indicator.show_count(cabinet.total())
	carry.lifted.connect(_on_lifted)
	carry.aimed.connect(_on_aimed)
	carry.placed.connect(_on_placed.unbind(1))
	carry.cancelled.connect(_on_cancelled)
	carry.stowed.connect(_on_stowed)
	cursor.targeted_hex_changed.connect(carry.aim)
	cursor.targeted_hex_changed.connect(_on_hex_targeted)
	_refresh_view()


## Registers what choosing `action` on a ring does (`RealmRing.register`).
func register_ring_action(
	action: StringName, label: String, handler: Callable, refusal: Callable = Callable()
) -> void:
	_ring.register(action, label, handler, refusal)


func is_ring_open() -> bool:
	return _ring.is_open()


## Opens the ring of the piece under the cursor. Does nothing, and returns false, while carrying,
## over an empty hex, or over a piece that offers no actions.
func open_ring_under_cursor() -> bool:
	if carry.is_carrying() or _ring.is_open():
		return false
	var occupant := state.occupant_at(cursor.targeted_hex)
	if occupant == null:
		return false
	return _ring.open_for(occupant, camera.unproject_position(occupant.global_position))


## Offers `fruit` at the shrine (`ShrineOfferings.offer`).
func offer(piece: BoardPiece, fruit: Fruit) -> void:
	_offerings.offer(piece, fruit)


## Gives the shrine's offering back and empties it (`ShrineOfferings.pull_out`).
func pull_out_offering(piece: BoardPiece) -> void:
	_offerings.pull_out(piece)


## Why `definition` may not be lifted from the Storeroom, or "" when it may. Ignores any carry.
func lift_refusal(definition: PieceDefinition) -> String:
	if storeroom.count(definition) <= 0:
		return NONE_LEFT
	if definition.vessel != null and state.shrine_room() <= 0:
		return SHRINE_CAPACITY_FULL % [state.shrines_standing(), state.shrine_capacity]
	return ""


## How many shrines stand against capacity, for a piece with a vessel; "" for anything else.
func standing_text(definition: PieceDefinition) -> String:
	if definition.vessel == null:
		return ""
	return SHRINES_STANDING % [state.shrines_standing(), state.shrine_capacity]


## Takes one of `definition` out of the Storeroom into hand. False, inert, if carrying or refused.
func lift_from_inventory(definition: PieceDefinition) -> bool:
	if carry.is_carrying() or lift_refusal(definition) != "":
		return false
	storeroom.take(definition)
	# A piece with no hexes: it stands nowhere until a commit gives it some, which is the whole
	# of "it came from stock" — the carry derives the rest from that. It is the ghost while held.
	# https://github.com/snackpackgames/cosmicparade/issues/127
	var piece := BoardPiece.create(definition, state)
	piece.carriable().grab_offset = piece.grab_offset_at(cursor.targeted_hex)
	pieces.add_child(piece)
	_inventory_piece = piece
	_held_piece = piece
	_built_for_carry = piece
	carry.lift(piece.carriable(), cursor.targeted_hex, -1)
	_announce_if_impossible(piece)
	return true


## The Inventory's pick: cancels any carry, then lifts `definition` from the Storeroom. A pick
## mid-carry is a swap and nothing more, so a refused lift after the cancel leaves the hand empty.
## https://github.com/snackpackgames/cosmicparade/issues/328
func pick_from_inventory(definition: PieceDefinition) -> bool:
	carry.cancel()
	return lift_from_inventory(definition)


## Puts the piece in hand into the Storeroom (#326). False, inert, for a wing, the Mooring, the
## Altar or an empty hand: only a piece the Storeroom keeps is stowed.
func stow() -> bool:
	if _held_piece == null or not storeroom.holds(_held_piece.definition):
		return false
	return carry.stow()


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
	_held_piece = occupant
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
	var tier := swell.next_tier()
	var arrived := swell.take_ring()
	if arrived.is_empty():
		return
	# Raising capacity grants that many shrines (#325).
	if tier != null and tier.shrine_capacity_delta > 0:
		storeroom.add(STOCK_SHRINE, tier.shrine_capacity_delta)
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
	storeroom.refill(STOREROOM_SET)
	workbench.refresh()


## One parade passes over the realm, in the tick's order: summons count down, every spirit is
## judged against the board as the player left it, offerings count down, and the boons that
## result are laid on the board. One ordered call and never a signal, because a signal's listeners
## have no guaranteed order. The `=` debug key fires it until the Parade action exists.
## https://github.com/snackpackgames/cosmicparade/issues/251
## https://github.com/snackpackgames/cosmicparade/issues/274
func pass_parade() -> ParadeReport:
	var report := ParadeReport.begin(circle)
	circle.begin_parade()
	circle.judge(state.vessel_placements(), state.zones())
	report.finish(circle, state.count_down_offerings())
	refresh_boons()
	spirit_layer.sync(circle, spirit_ground, state.altar_hexes())
	_spirits.follow_sync()
	parade_passed.emit()
	return report


## The realm takes a parade's return: one parade passes, then the rewards are paid, then the card
## opens on what changed.
## https://github.com/snackpackgames/cosmicparade/issues/350
func come_home(adherents: int, materials: Dictionary[GameData, int]) -> void:
	var report := pass_parade()
	balance.grant(adherents)
	for item in materials:
		stock.add(item, materials[item])
	refresh_readout()
	away_card.open(RewardText.line(adherents, materials), report)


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


func _on_away_card_spirit_chosen(record: SpiritRecord) -> void:
	var spirit := spirit_layer.spirit_for(record)
	if spirit != null:
		select_spirit(spirit)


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
	if board.mooring_node() == null:
		return
	var ship := board.mooring_node().ship()
	if ship.is_departing():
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
		or sail_panel.is_open()
		or sailing
		or _spirits.is_open()
		or inventory.is_menu_open()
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


func _redraw_after_offering() -> void:
	board.zones = state.zones()
	board.rebuild(state.geometry.hexes())
	_refresh_view()


func _open_sail_panel_from_ring(_piece: BoardPiece) -> void:
	open_sail_panel()


## Opens the sail panel on the bags that can travel, read as they stand now. Inert while carrying,
## while a modal has the player's attention, and while the ship is already away.
func open_sail_panel() -> void:
	if carry.is_carrying() or sailing:
		return
	sail_panel.open(cabinet.snapshot())


func _ship_under_pointer() -> bool:
	var mooring_node := board.mooring_node()
	if _mouse_point == null or mooring_node == null:
		return false
	return mooring_node.ship().is_under_pointer(camera, _mouse_point)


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
		elif _ship_under_pointer():
			open_sail_panel()
		elif not select_spirit_at_cursor() and not open_ring_under_cursor():
			lift_under_cursor()
	elif event.is_action_pressed("realm_cancel"):
		carry.cancel()
	elif event.is_action_pressed("realm_stow"):
		stow()
	elif event.is_action_pressed("realm_roster"):
		open_roster()
	elif event.is_action_pressed("realm_inventory"):
		inventory.open_menu()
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


# DEBUG ONLY: the menu is hidden outside a debug build; its buttons run the same dispatch as the
# debug keys.
func _set_up_debug_menu() -> void:
	debug_menu.visible = OS.is_debug_build()
	debug_menu.terrain.bind(board, cursor)
	debug_menu.show_debug_actions(RealmDebugActions.ALL, RealmDebugActions.CURSOR)
	debug_menu.debug_action_requested.connect(run_debug_action)


# DEBUG ONLY, in key order, `1` to `0`, then the parade on `=`. Every affordance is a declared
# InputMap action, which is what lets `test_project_settings.gd` pin its binding: the six that were
# raw keycodes had no test, and that is how they came to sit on the editor's own run controls
# unnoticed.
# https://github.com/snackpackgames/cosmicparade/issues/76
func _debug_input(event: InputEvent) -> void:
	_debug_actions.run_from_event(event, false)


# DEBUG ONLY: the tile keys, `0` and `-`, and the sails on `]`. True when the event was one.
func _tile_debug_input(event: InputEvent) -> bool:
	return _debug_actions.run_from_event(event, true)


## DEBUG ONLY: runs one debug action, from its key or from the debug menu. See `RealmDebugActions`.
func run_debug_action(action: StringName) -> bool:
	return _debug_actions.run(action)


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
	inventory.set_carrying(true, _held_piece.definition.piece_name if _held_piece else "")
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
	refresh_readout()


# What a wing shook loose goes back to the Storeroom and is no longer a piece on the board. The wing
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
		var from_world := cursor.global_position
		if not piece.hexes.is_empty():
			from_world = HexCoordinates.center_of(piece.hexes[0])
		_return_to_storeroom(piece, from_world)
		piece.queue_free()


func _on_carry_ended() -> void:
	inventory.set_carrying(false, "")
	_inventory_piece = null
	_held_piece = null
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
# back to the Storeroom.
func _on_cancelled() -> void:
	_unwire_wing_swell()
	var returned := _inventory_piece
	var built := _built_for_carry
	_on_carry_ended()
	if returned != null:
		_return_to_storeroom(returned, cursor.global_position)
	if built != null:
		built.queue_free()


# A stowed piece is off the board already (its lift detached it), so it only goes home.
func _on_stowed() -> void:
	var piece := _held_piece
	_on_carry_ended()
	_return_to_storeroom(piece, cursor.global_position)
	piece.queue_free()


# A piece back off the board or out of a lift: its offering to the fruit, itself to the Storeroom
# at once, then a flight from `from_world` into the showing Inventory shell (#326, #336). The
# caller frees the node.
func _return_to_storeroom(piece: BoardPiece, from_world: Vector3) -> void:
	var vessel := piece.vessel()
	if vessel != null and vessel.holds_offering():
		fruit_stock.give_back(vessel.offering, vessel.parades_left)
		vessel.empty()
	var definition := piece.definition
	storeroom.add(definition)
	piece_returned.emit(definition)
	PieceFlight.launch(
		flight_layer, definition, camera.unproject_position(from_world),
		inventory.target_position(definition), inventory.pulse.bind(definition)
	)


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
	refresh_readout()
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
func refresh_readout() -> void:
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
