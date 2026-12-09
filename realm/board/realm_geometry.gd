class_name RealmGeometry
extends RefCounted
## The realm board's extent, generated rather than stored: a radial core of some radius plus an
## ordered set of placed wings. The origin never moves, so placed furniture keeps its
## coordinates through every Swell. Nothing downstream knows a hex is on a wing.
## https://github.com/snackpackgames/cosmicparade/issues/50
## https://github.com/snackpackgames/cosmicparade/issues/53

const CORE_START_RADIUS := 3
const CORE_MAX_RADIUS := 5
## Where a fresh realm's Shipyard Mooring stands: rooted just outside the middle of a rim edge, two
## edges to the right of the one nearest the default camera, its stem pointing along (0, -1). (#232)
const MOORING_START_ANCHOR := Vector2i(2, -4)
const MOORING_START_STEPS := 3
## The pier's stem in its shape's unrotated frame.
const _STEM := Vector2i(0, 1)

var core_radius := CORE_START_RADIUS
var wings: Array[PlacedWing] = []
## The wing in hand, or null. A slot rather than a flag on `PlacedWing`: only one wing is ever
## carried, and being absent from `wings` keeps it off the board for `hexes()`, `_recache()`,
## `has_hex()` and `wing_index_at()` without any of them learning it exists. It is parked here
## rather than dropped so a relocation moves the same object, which anything keyed to it needs.
var carried: PlacedWing = null
## The Shipyard Mooring's pier, or null. Its own slot rather than one of `wings`, so it never
## counts as one of Swell's four; the one wing a rule knows about (#225). In hand it stays set,
## like `carried`, so a move relocates the same object.
var mooring: PlacedWing = null
var mooring_in_hand := false

# A cache of the two generators above, rebuilt on every mutation. Never a second authority.
var _hexes: Dictionary = {}


func _init() -> void:
	_recache()


func hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = HexCoordinates.disc(Vector2i.ZERO, core_radius)
	for wing in wings:
		result.append_array(wing.hexes())
	result.append_array(mooring_hexes())
	return result


func mooring_hexes() -> Array[Vector2i]:
	if mooring == null or mooring_in_hand:
		return [] as Array[Vector2i]
	return mooring.hexes()


func stem_direction() -> Vector2i:
	if mooring == null:
		return Vector2i.ZERO
	return HexCoordinates.rotate(_STEM, mooring.steps)


func has_hex(hex: Vector2i) -> bool:
	return _hexes.has(hex)


func is_edge_hex(hex: Vector2i) -> bool:
	if not has_hex(hex):
		return false
	for neighbor in HexCoordinates.neighbors(hex):
		if not has_hex(neighbor):
			return true
	return false


func wing_index_at(hex: Vector2i) -> int:
	for index in wings.size():
		if wings[index].hexes().has(hex):
			return index
	return -1


func rings_remaining() -> int:
	return CORE_MAX_RADIUS - core_radius


## Grows the core by one ring while rings remain, and returns the hexes that arrived. Past the
## ceiling a Swell is a wing attachment the player sites, so this adds nothing. A pier rooted in
## the new ring is pushed one step out along its stem; only its root can lie in that ring, since
## no other pier hex has a board neighbour.
func swell() -> Array[Vector2i]:
	if rings_remaining() <= 0:
		return [] as Array[Vector2i]
	core_radius += 1
	if not mooring_hexes().is_empty() and \
			HexCoordinates.distance(Vector2i.ZERO, mooring.anchor) == core_radius:
		mooring.anchor += stem_direction()
	_recache()
	return HexCoordinates.ring(Vector2i.ZERO, core_radius)


func can_attach(shape: WingShape, steps: int, anchor: Vector2i) -> bool:
	return _is_attachable(PlacedWing.new(shape, steps, anchor).hexes())


## Attaches the wing and returns the hexes it added, or nothing if the siting is illegal.
func attach(shape: WingShape, steps: int, anchor: Vector2i) -> Array[Vector2i]:
	var wing := PlacedWing.new(shape, steps, anchor)
	var added := wing.hexes()
	if not _is_attachable(added):
		return [] as Array[Vector2i]
	wings.append(wing)
	_recache()
	return added


## Sets the carried wing down at a new orientation and anchor, and returns the hexes it added.
## An illegal siting returns nothing and leaves the wing in hand and unmoved: the siting is
## checked before anything is mutated, so a refusal never strands it between board and hand.
func reattach(steps: int, anchor: Vector2i) -> Array[Vector2i]:
	if carried == null:
		return [] as Array[Vector2i]
	var added := PlacedWing.new(carried.shape, steps, anchor).hexes()
	if not _is_attachable(added):
		return [] as Array[Vector2i]
	carried.steps = steps
	carried.anchor = anchor
	wings.append(carried)
	carried = null
	_recache()
	return added


## Whether the pier may stand at this orientation and anchor: no pier hex is board, the root
## has a board neighbour, and no other pier hex has one. The pier's own hexes are not board here.
func can_moor(steps: int, anchor: Vector2i) -> bool:
	if mooring == null:
		return false
	return _is_moorable(PlacedWing.new(mooring.shape, steps, anchor).hexes())


## The first siting of the pier. Returns the hexes it added, or nothing if the siting is illegal
## or a pier is already moored.
func moor(shape: WingShape, steps: int, anchor: Vector2i) -> Array[Vector2i]:
	if mooring != null:
		return [] as Array[Vector2i]
	var added := PlacedWing.new(shape, steps, anchor).hexes()
	if not _is_moorable(added):
		return [] as Array[Vector2i]
	mooring = PlacedWing.new(shape, steps, anchor)
	_recache()
	return added


## Takes the pier into hand and returns the hexes it took away. Always allowed: it is a leaf.
func lift_mooring() -> Array[Vector2i]:
	var removed := mooring_hexes()
	if removed.is_empty():
		return removed
	mooring_in_hand = true
	_recache()
	return removed


## Sets the pier in hand down, and returns the hexes it added. An illegal siting returns nothing
## and leaves it in hand and unmoved, checked before anything is mutated.
func remoor(steps: int, anchor: Vector2i) -> Array[Vector2i]:
	if mooring == null or not mooring_in_hand:
		return [] as Array[Vector2i]
	var added := PlacedWing.new(mooring.shape, steps, anchor).hexes()
	if not _is_moorable(added):
		return [] as Array[Vector2i]
	mooring.steps = steps
	mooring.anchor = anchor
	mooring_in_hand = false
	_recache()
	return added


## A lift is refused when it would leave the rest of the board not edge-connected: wings may
## chain, so lifting the one another hangs off would orphan hexes.
func can_lift_wing(index: int) -> bool:
	if index < 0 or index >= wings.size():
		return false
	var lifted: Dictionary = {}
	for hex in wings[index].hexes():
		lifted[hex] = true
	var remaining: Dictionary = {}
	for hex: Vector2i in _hexes:
		if not lifted.has(hex):
			remaining[hex] = true
	return _is_one_patch(remaining)


## Lifts the wing and returns the hexes it took away, or nothing if the lift is refused.
func lift_wing(index: int) -> Array[Vector2i]:
	if not can_lift_wing(index):
		return [] as Array[Vector2i]
	carried = wings[index]
	var removed := carried.hexes()
	wings.remove_at(index)
	_recache()
	return removed


func _recache() -> void:
	_hexes.clear()
	for hex in hexes():
		_hexes[hex] = true


func _is_attachable(wing_hexes: Array[Vector2i]) -> bool:
	var pier := mooring_hexes()
	var shares_an_edge := false
	for hex in wing_hexes:
		if has_hex(hex):
			return false
		for neighbor in HexCoordinates.neighbors(hex):
			if pier.has(neighbor):
				return false
			if has_hex(neighbor):
				shares_an_edge = true
	return shares_an_edge


## The siting rule (#225), with pier_hexes[0] the root.
func _is_moorable(pier_hexes: Array[Vector2i]) -> bool:
	var own := mooring_hexes()
	var is_board := func(hex: Vector2i) -> bool: return has_hex(hex) and not own.has(hex)
	for hex in pier_hexes:
		if is_board.call(hex):
			return false
	var root_touches := false
	for index in pier_hexes.size():
		for neighbor in HexCoordinates.neighbors(pier_hexes[index]):
			if not is_board.call(neighbor):
				continue
			if index > 0:
				return false
			root_touches = true
	return root_touches


func _is_one_patch(hex_set: Dictionary) -> bool:
	if hex_set.is_empty():
		return true
	var unreached := hex_set.duplicate()
	var start: Vector2i = unreached.keys()[0]
	unreached.erase(start)
	var frontier: Array[Vector2i] = [start]
	var reached := 1
	while not frontier.is_empty():
		for neighbor in HexCoordinates.neighbors(frontier.pop_back()):
			if unreached.erase(neighbor):
				frontier.append(neighbor)
				reached += 1
	return reached == hex_set.size()
