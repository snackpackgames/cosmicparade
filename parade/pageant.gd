class_name Pageant
extends RefCounted
## One solo pageant, from landing to the reward roll (#347, #348, #353, #354). Every action returns
## the ordered log of what happened, covering the player's turn and the opening of the next round,
## up to the next decision. All randomness comes from the one RNG it is given.
## https://github.com/snackpackgames/cosmicparade/issues/348

enum Phase { CHOOSE_BAG, CHOOSE_OBJECTIVE, TURN, ENDED }

const OFFERED := 3
const DRAWN_PER_ROUND := 3

var phase := Phase.CHOOSE_BAG
var ground: ParadeGround
var board: ParadeBoard
var bags: Array[BagSnapshot] = []
var demands: Array[Demand] = []
var objective_offers: Array[Objective] = []
var score: PageantScore
var drawn: Array[Tile] = []
var round_number := 0
var bag_total := 0
var result: PageantResult

var _roster: TileRoster
var _rng: RandomNumberGenerator
var _cascade: RuleCascade
var _pile: DrawPile
var _log: Array[PageantEvent] = []


func _init(
	new_ground: ParadeGround,
	new_bags: Array[BagSnapshot],
	roster: TileRoster,
	rng: RandomNumberGenerator,
) -> void:
	ground = new_ground
	bags = new_bags
	_roster = roster
	_rng = rng
	board = ground.board()
	_cascade = RuleCascade.new(board)
	_cascade.recorded.connect(_on_recorded)
	demands.assign(_offer(ground.demand_pool))
	objective_offers.assign(_offer(ground.objective_pool))
	score = PageantScore.new(demands)


func choose_bag(index: int) -> bool:
	if phase != Phase.CHOOSE_BAG or index < 0 or index >= bags.size():
		return false
	_pile = DrawPile.new(bags[index].tiles)
	bag_total = _pile.size()
	phase = Phase.CHOOSE_OBJECTIVE
	return true


func choose_objective(index: int) -> Array[PageantEvent]:
	if phase != Phase.CHOOSE_OBJECTIVE or index < 0 or index >= objective_offers.size():
		return []
	_log = []
	score.objective = objective_offers[index]
	phase = Phase.TURN
	_open_round()
	return _log


func place(drawn_index: int, hex: Vector2i) -> Array[PageantEvent]:
	if phase != Phase.TURN or drawn_index < 0 or drawn_index >= drawn.size():
		return []
	if not can_place(hex):
		return []
	_log = []
	score.begin_cascade()
	var tile: Tile = drawn.pop_at(drawn_index)
	_cascade.place(tile, hex)
	_pile.put_back(_cascade.returned)
	_end_turn()
	return _log


func pass_turn() -> Array[PageantEvent]:
	if phase != Phase.TURN:
		return []
	_log = []
	_end_turn()
	return _log


func withdraw() -> Array[PageantEvent]:
	if phase != Phase.TURN:
		return []
	_log = []
	_end(PageantResult.Outcome.WITHDREW)
	return _log


## On the ground, with no tile.
func can_place(hex: Vector2i) -> bool:
	return board.has_hex(hex) and board.tile_at(hex) == null


## The pile plus the drawn tiles.
func tiles_in_bag() -> int:
	return (_pile.size() if _pile != null else 0) + drawn.size()


func next_blight() -> Array[Vector2i]:
	return BlightSpread.next(board, ground.spread)


func charges_on(placed: PlacedTile) -> int:
	return _cascade.charges_on(placed)


func _open_round() -> void:
	round_number += 1
	var started := PageantEvent.of(PageantEvent.Kind.ROUND_STARTED)
	started.amount = round_number
	_log.append(started)
	score.begin_cascade()
	_cascade.step_blight(ground.spread)
	_pile.put_back(_cascade.returned)
	drawn = _pile.draw(DRAWN_PER_ROUND, _rng)
	var drew := PageantEvent.of(PageantEvent.Kind.DRAWN)
	drew.amount = drawn.size()
	_log.append(drew)


func _end_turn() -> void:
	_pile.put_back(drawn)
	drawn = []
	if board.clean_percent() >= ground.cleanse_target:
		_end(PageantResult.Outcome.CLEANSED)
	elif round_number >= ground.round_limit:
		_end(PageantResult.Outcome.ROUND_LIMIT)
	else:
		_open_round()


## Dice: 1, +2 for the cleanse, +1 for the objective (#347).
func _end(outcome: PageantResult.Outcome) -> void:
	result = PageantResult.new()
	result.outcome = outcome
	result.score = score.points
	result.tier = RewardTier.reached(ground.reward_tiers, score.points)
	result.clean_percent = board.clean_percent()
	result.rounds = round_number
	result.objective_met = score.objective_met
	var dice := 1
	if outcome == PageantResult.Outcome.CLEANSED:
		dice += 2
	if score.objective_met:
		dice += 1
	var modifiers: Array[RewardModifier] = [DomainShareModifier.new(board.domain_shares())]
	result.dice = RewardRoll.roll(dice, result.tier, _roster, modifiers, _rng)
	phase = Phase.ENDED
	_log.append(PageantEvent.of(PageantEvent.Kind.ENDED))


## Each cascade event goes into the log at once, followed by whatever it pays.
func _on_recorded(event: PageantEvent) -> void:
	_log.append(event)
	_log.append_array(score.hear(event, board))


## OFFERED entries from a copy of the pool, without duplicates.
func _offer(pool: Array) -> Array:
	var left := pool.duplicate()
	var offered := []
	while offered.size() < OFFERED and not left.is_empty():
		offered.append(left.pop_at(_rng.randi_range(0, left.size() - 1)))
	return offered
