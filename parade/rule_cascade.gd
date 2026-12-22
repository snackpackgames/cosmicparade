class_name RuleCascade
extends RefCounted
## Resolves tile rules on the parade ground as one first-in, first-out cascade (#349, #360): each
## queued event lets the tile it names act, then asks every unflipped tile's showing trigger
## whether it answers. A tile flips at most once per cascade, and a tile on its second flip
## returns to the bag when the cascade ends.
## https://github.com/snackpackgames/cosmicparade/issues/349
## https://github.com/snackpackgames/cosmicparade/issues/360

## Emitted as each event happens, while the board shows that moment.
signal recorded(event: PageantEvent)

const QUEUED: Array[PageantEvent.Kind] = [
	PageantEvent.Kind.PLACED,
	PageantEvent.Kind.FLIPPED,
	PageantEvent.Kind.BLIGHTED,
	PageantEvent.Kind.MELD_FORMED,
	PageantEvent.Kind.BURGEON_FORMED,
]

## The tiles the last run sent back to the bag.
var returned: Array[Tile] = []

var _board: ParadeBoard
var _log: Array[PageantEvent] = []
var _queue: Array[PageantEvent] = []
var _flipped: Dictionary[PlacedTile, bool] = {}
## Per shape, what it held at the last refresh: [meld, meld of three, burgeon].
var _held: Dictionary[ParadeShape, Array] = {}


func _init(board: ParadeBoard) -> void:
	_board = board
	for shape in _board.shapes:
		_held[shape] = overlaps(board, shape)


## How far a projecting effect reaches for this tile: its place, a blessing's extra step, and one
## more per tile its tally counts now.
static func projection_of(board: ParadeBoard, placed: PlacedTile, effect: TileEffect) -> int:
	return TileMatch.steps_of(effect.where, placed.boosted) + tally_of(board, placed, effect)


## The tiles an effect's "for each" counts now, 0 without one. A blessing never widens it.
static func tally_of(board: ParadeBoard, placed: PlacedTile, effect: TileEffect) -> int:
	if effect.for_each == null:
		return 0
	return TileMatch.matching(board, placed, effect.for_each.where, effect.for_each.whose).size()


## What a shape holds now: [meld, meld of three, burgeon].
static func overlaps(board: ParadeBoard, shape: ParadeShape) -> Array[bool]:
	var distinct := board.distinct_domains(shape)
	return [
		distinct >= 2,
		shape.is_triangle() and distinct >= 3,
		not board.burgeon_domains(shape).is_empty(),
	]


## The caller has checked that the hex is on the board and free.
func place(tile: Tile, hex: Vector2i) -> Array[PageantEvent]:
	_begin()
	var placed := PlacedTile.create(tile, hex)
	placed.boosted = _board.use_blessing(hex)
	_board.put(placed)
	_record(_event(PageantEvent.Kind.PLACED, placed))
	_refresh()
	_run()
	return _log


func step_blight(count: int) -> Array[PageantEvent]:
	_begin()
	for hex in BlightSpread.next(_board, count):
		_board.blight(hex)
		_record(PageantEvent.of(PageantEvent.Kind.BLIGHTED, hex))
	_run()
	return _log


## The root charges every guard on the board holds for this tile.
func charges_on(placed: PlacedTile) -> int:
	var total := 0
	for rooter in _board.tiles():
		for guard in rooter.guards:
			total += guard.left_for(rooter, placed)
	return total


func _begin() -> void:
	_log = []
	_queue = []
	_flipped = {}
	returned = []


func _run() -> void:
	while not _queue.is_empty():
		var event: PageantEvent = _queue.pop_front()
		var acts := (
			event.kind in [PageantEvent.Kind.PLACED, PageantEvent.Kind.FLIPPED]
			and not event.placed.is_leaving()
		)
		if acts:
			_act(event.placed)
			_refresh()
		for placed in _board.tiles():
			if not _flipped.has(placed) and _answers(placed, event):
				_turn(placed, false)
	for placed in _board.tiles():
		if not placed.is_leaving():
			continue
		_board.remove(placed)
		returned.append(placed.tile)
		_record(_event(PageantEvent.Kind.RETURNED, placed))
		if placed.tile.lustre != null and placed.tile.lustre.ability is BlessAction:
			_board.leave_blessing(placed.hex)
			_record(_event(PageantEvent.Kind.BLESSED, placed))
	_refresh(true)


func _turn(placed: PlacedTile, by_effect: bool) -> void:
	placed.flips += 1
	placed.front_up = not placed.front_up
	placed.projection_steps = -1
	placed.guards = []
	_flipped[placed] = true
	var event := _event(PageantEvent.Kind.FLIPPED, placed)
	event.by_effect = by_effect
	_record(event)
	_refresh()


## The showing face acts: the glaze effect then the lustre ability on the front, the clay effect on
## the back.
func _act(placed: PlacedTile) -> void:
	var effects: Array[TileEffect] = []
	if placed.front_up:
		effects.append(placed.tile.front_effect())
		if placed.tile.lustre != null:
			effects.append(placed.tile.lustre.ability)
	else:
		effects.append(placed.tile.back_effect())
	for effect in effects:
		if effect != null:
			_apply(placed, effect)


func _apply(placed: PlacedTile, effect: TileEffect) -> void:
	var count := tally_of(_board, placed, effect)
	if effect is FlipAction:
		if effect.for_each != null and count == 0:
			return
		for target in TileMatch.matching(
			_board, placed, effect.where, effect.whose, placed.boosted
		):
			if _flipped.has(target):
				continue
			if _spend_charge(target):
				_record(_event(PageantEvent.Kind.SHIELDED, target))
			else:
				_turn(target, true)
	elif effect is ProjectAction:
		placed.projection_steps = projection_of(_board, placed, effect)
	elif effect is RootAction:
		placed.guards.append(
			RootGuard.create(effect.where, effect.whose, placed.boosted, 1 + count)
		)
	elif effect is ManifestAction:
		var spirit := placed.tile.lustre.spirit if placed.tile.lustre != null else null
		if spirit != null:
			_board.add_zone(placed.hex, 2 if placed.boosted else 1, spirit.domain)
			_record(_event(PageantEvent.Kind.MANIFESTED, placed))
	# BlessAction does nothing until its tile returns.


func _spend_charge(target: PlacedTile) -> bool:
	for rooter in _board.tiles():
		for guard in rooter.guards:
			if guard.left_for(rooter, target) > 0:
				guard.spent[target] = guard.spent.get(target, 0) + 1
				return true
	return false


## Whether the tile's showing trigger answers the event. A blessing never widens a trigger.
func _answers(placed: PlacedTile, event: PageantEvent) -> bool:
	var trigger := placed.tile.front_trigger() if placed.front_up else placed.tile.back_trigger()
	if trigger == null:
		return false
	var steps := TileMatch.steps_of(trigger.where)
	if trigger is PlacedTrigger:
		return event.kind == PageantEvent.Kind.PLACED and _matches(placed, event, trigger)
	if trigger is FlipsTrigger:
		return event.kind == PageantEvent.Kind.FLIPPED and _matches(placed, event, trigger)
	if trigger is MeldTrigger:
		return event.kind == PageantEvent.Kind.MELD_FORMED and _near(placed, event.shape, steps)
	if trigger is BurgeonTrigger:
		return event.kind == PageantEvent.Kind.BURGEON_FORMED and _near(placed, event.shape, steps)
	if trigger is BlightTrigger:
		return (
			event.kind == PageantEvent.Kind.BLIGHTED
			and HexCoordinates.distance(placed.hex, event.hex) <= steps
		)
	if trigger is PresentTrigger:
		var present := TileMatch.matching(_board, placed, trigger.where, trigger.whose)
		return present.size() >= trigger.threshold
	return false


func _matches(placed: PlacedTile, event: PageantEvent, trigger: TileTrigger) -> bool:
	return TileMatch.is_match(placed, event.placed, trigger.where, trigger.whose)


func _near(placed: PlacedTile, shape: ParadeShape, steps: int) -> bool:
	for hex in shape.hexes:
		if HexCoordinates.distance(placed.hex, hex) <= steps:
			return true
	return false


## Cleanses held blight, then announces every overlap a shape holds now and did not before.
func _refresh(quiet := false) -> void:
	for hex in _board.cleanse_held():
		if not quiet:
			_record(PageantEvent.of(PageantEvent.Kind.CLEANSED, hex))
	var kinds: Array[PageantEvent.Kind] = [
		PageantEvent.Kind.MELD_FORMED,
		PageantEvent.Kind.MELD_OF_THREE_FORMED,
		PageantEvent.Kind.BURGEON_FORMED,
	]
	for shape in _board.shapes:
		var now := overlaps(_board, shape)
		var before: Array = _held[shape]
		for i in kinds.size():
			if now[i] and not before[i] and not quiet:
				var event := PageantEvent.of(kinds[i], shape.hexes[0])
				event.shape = shape
				_record(event)
		_held[shape] = now




func _event(kind: PageantEvent.Kind, placed: PlacedTile) -> PageantEvent:
	var event := PageantEvent.of(kind, placed.hex)
	event.placed = placed
	event.tile = placed.tile
	event.front_up = placed.front_up
	return event


func _record(event: PageantEvent) -> void:
	_log.append(event)
	recorded.emit(event)
	if event.kind in QUEUED:
		_queue.append(event)
