class_name Parade
extends Node3D
## The parade scene: one solo pageant on its ground (#357). The rules run in `Pageant`; this scene
## shows the ground, carries the drawn tile to a hex with the carry verb, and plays back what each
## action did. Run alone (F6) it builds its own pageant on the first ground.
## https://github.com/snackpackgames/cosmicparade/issues/357

signal finished(result: PageantResult)

## The sidebar's width in pixels at 1920×1080; the camera keeps the ground left of it.
const SIDEBAR_WIDTH := 460
const FIELD_OF_VIEW := 50.0
const PITCH_DEGREES := 55.0
const DISTANCE := 22.0
## The view aims this far south of the ground's centre, so the near rim clears the bottom edge.
const AIM_SOUTH := 1.0
## Shifts the view so the ground sits centred in the part of the screen the sidebar leaves.
const H_OFFSET := 4.3
## How many tiles the bag built for a parade run alone holds.
const ALONE_BAG_SIZE := 12

var pageant: Pageant
## The drawn tile in hand, or null.
var hand: DrawnTile

var _ground: ParadeGround
var _bags: Array[BagSnapshot] = []
var _roster: TileRoster
var _rng: RandomNumberGenerator
var _held_index := -1
# True while a skip lands the rest of a log, so nothing animates over it.
var _skipping := false
# True once Sail home is heard, so a second press finishes nothing.
var _sailed := false

@onready var ground_view: GroundView = $GroundView
@onready var cursor: HexCursor = $HexCursor
@onready var carry: Carry = $Carry
@onready var camera: Camera3D = $Camera3D
@onready var log_player: LogPlayer = $LogPlayer
@onready var sidebar: ParadeSidebar = $HUD/ParadeSidebar
@onready var results: PageantResults = $HUD/PageantResults


## Called before `add_child`.
func configure(
	ground: ParadeGround, bags: Array[BagSnapshot], roster: TileRoster, rng: RandomNumberGenerator
) -> void:
	_ground = ground
	_bags = bags
	_roster = roster
	_rng = rng


func _ready() -> void:
	if _ground == null:
		_configure_alone()
	pageant = Pageant.new(_ground, _bags, _roster, _rng)
	_place_camera()
	ground_view.build(pageant.board)
	ground_view.sync(pageant.next_blight())
	cursor.targeted_hex_changed.connect(carry.aim)
	carry.aimed.connect(_on_aimed)
	carry.cancelled.connect(_clear_hand)
	log_player.event_played.connect(_on_event_played)
	log_player.done.connect(_on_log_done)
	cursor.targeted_hex_changed.connect(_inspect_at)
	carry.lifted.connect(_on_lifted)
	sidebar.bind(pageant)
	sidebar.bag_chosen.connect(_choose_bag)
	sidebar.objective_chosen.connect(_choose_objective)
	sidebar.tile_chosen.connect(lift)
	sidebar.pass_pressed.connect(_take_turn.bind(pageant.pass_turn))
	sidebar.withdraw_pressed.connect(_take_turn.bind(pageant.withdraw))
	results.sail_home.connect(_sail_home)


## Takes drawn tile `drawn_index` in hand at the targeted hex. False when there is no such tile,
## it is not the player's turn, a tile is already in hand, or a log is still playing.
func lift(drawn_index: int) -> bool:
	if pageant.phase != Pageant.Phase.TURN or carry.is_carrying() or log_player.is_playing():
		return false
	if drawn_index < 0 or drawn_index >= pageant.drawn.size():
		return false
	_held_index = drawn_index
	hand = preload("res://parade/view/drawn_tile.tscn").instantiate()
	hand.configure(pageant.drawn[drawn_index], [GroundRule.new(pageant)] as Array[CarryRule])
	add_child(hand)
	hand.carriable.committed.connect(_on_committed)
	carry.lift(hand.carriable, cursor.targeted_hex)
	return true


## Plays back what a pageant action did a beat at a time, then shows the board as it now stands.
func act(log: Array[PageantEvent]) -> void:
	sidebar.set_enabled(false)
	log_player.play(log)


func _unhandled_input(event: InputEvent) -> void:
	if results.is_open():
		return
	# While a log plays, the press only finishes it: it never also places or lifts.
	if log_player.is_playing() and event.is_action_pressed("realm_lift_or_place"):
		get_viewport().set_input_as_handled()
		_skipping = true
		log_player.finish()
		_skipping = false
		return
	if event is InputEventMouseMotion:
		var hex: Variant = cursor.hex_under_pointer(camera, event.position)
		if hex != null:
			cursor.aim_at(hex)
	elif _is_target_press(event):
		cursor.step(Input.get_vector(
			"realm_target_left", "realm_target_right", "realm_target_forward", "realm_target_back"
		))
	elif event.is_action_pressed("realm_lift_or_place"):
		carry.place()
	elif event.is_action_pressed("realm_cancel"):
		carry.cancel()


func _on_event_played(event: PageantEvent) -> void:
	ground_view.play_event(event, 0.0 if _skipping else log_player.beat)
	sidebar.hear(event)


func _on_log_done() -> void:
	ground_view.sync(pageant.next_blight())
	sidebar.refresh()
	sidebar.set_enabled(true)
	_inspect_at(cursor.targeted_hex)
	if pageant.phase == Pageant.Phase.ENDED:
		results.open(pageant.result)


func _sail_home() -> void:
	if _sailed:
		return
	_sailed = true
	finished.emit(pageant.result)


func _choose_bag(index: int) -> void:
	if pageant.choose_bag(index):
		sidebar.refresh()


func _choose_objective(index: int) -> void:
	act(pageant.choose_objective(index))


# Pass and Withdraw: a tile in hand goes back to the draw first.
func _take_turn(action: Callable) -> void:
	if log_player.is_playing():
		return
	carry.cancel()
	act(action.call())


func _on_lifted(_thing: Carriable) -> void:
	sidebar.set_focusable(false)


func _inspect_at(hex: Vector2i) -> void:
	sidebar.inspect(pageant.board.tile_at(hex))


func _is_target_press(event: InputEvent) -> bool:
	for action in ["realm_target_left", "realm_target_right",
			"realm_target_forward", "realm_target_back"]:
		if event.is_action_pressed(action):
			return true
	return false


func _on_aimed(hexes: Array[Vector2i], verdict: CarryVerdict) -> void:
	ground_view.mark_refused(verdict.failing_hexes)
	ground_view.show_preview(
		PlacementPreview.of(pageant.board, hand.tile, hexes[0]) if verdict.allowed else null
	)


func _on_committed(hexes: Array[Vector2i], _orientation: int, _origin: Vector2i) -> void:
	var index := _held_index
	_clear_hand()
	act(pageant.place(index, hexes[0]))


func _clear_hand() -> void:
	if hand != null:
		hand.queue_free()
	hand = null
	_held_index = -1
	ground_view.show_preview(null)
	ground_view.mark_refused([] as Array[Vector2i])
	sidebar.set_focusable(true)


# A fixed view, no controls: pitched down at the ground from the south, shifted so the
# ground clears the sidebar.
func _place_camera() -> void:
	var pitch := deg_to_rad(PITCH_DEGREES)
	camera.fov = FIELD_OF_VIEW
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)) * DISTANCE + Vector3(0.0, 0.0, AIM_SOUTH)
	camera.rotation = Vector3(-pitch, 0.0, 0.0)
	camera.h_offset = H_OFFSET


# Run alone: the first ground, and one bag built from the placeholder roster's clays and glazes.
func _configure_alone() -> void:
	_ground = load(ParadeGround.FIRST_PATH)
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_rng = RandomNumberGenerator.new()
	_rng.randomize()
	var bag := BagSnapshot.new()
	bag.bag_name = "Placeholder bag"
	for i in ALONE_BAG_SIZE:
		var atmosphere := Atmosphere.Kind.OXIDATION if i % 2 == 0 else Atmosphere.Kind.REDUCTION
		bag.tiles.append(Tile.create(
			_roster.clays[i % _roster.clays.size()],
			_roster.glazes[(i >> 1) % _roster.glazes.size()],
			atmosphere
		))
	_bags = [bag] as Array[BagSnapshot]
