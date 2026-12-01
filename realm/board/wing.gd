class_name Wing
extends Node3D
## One wing on the board, as a node. The board used to hold every hex space as a flat pile;
## giving each wing its own node gives wing behaviour somewhere to live. The figure itself
## stays data in `WingShape` -- the scene authors no hexes, so there is one source of offsets.
##
## Carrying is a component: a `Carriable` child built from the shape, judged by a
## `WingAttachRule`. The component only answers and announces; this node reacts to its signals
## and is the one that lifts or re-attaches itself in the geometry, carrying what stands on it.
## What differs from a piece is that a wing *is* board, so it projects no influence and asks
## nothing of the ground, and it cycles only the rotations its shape makes distinct.
## https://github.com/snackpackgames/cosmicparade/issues/53
## https://github.com/snackpackgames/cosmicparade/issues/54
## https://github.com/snackpackgames/cosmicparade/issues/61

## Emitted when a wing the realm has just bought is set down for the first time, so the board can
## take this node as the one that draws it.
signal attached(placed: PlacedWing)

const SCENE_PATH := "res://realm/board/wing.tscn"

## Identity is how the board matches a wing to its node. Null for a wing bought by a Swell until
## it is attached.
var wing: PlacedWing
var shape: WingShape
## The pieces lifted off because they straddled the seam, in the order they were found. Returning
## them costs nothing: https://github.com/snackpackgames/cosmicparade/issues/53
var displaced: Array[BoardPiece] = []

# Which anchor this node was last drawn at. Kept because it is not always where the wing is:
# `RealmGeometry.reattach` re-anchors the same `PlacedWing` and the board redraws afterwards, so
# between those two the wing has moved and the node has not.
var _drawn_anchor: Vector2i

# Per-carry state, reset by `begin_carry`. `_origin_index` is the wing it was lifted from, or -1
# for a wing the realm has just bought.
var _state: RealmState
var _origin_index := -1
var _origin_anchor := Vector2i.ZERO
var _origin_steps := 0
var _travelling: Array[BoardPiece] = []
var _straddling: Array[BoardPiece] = []
var _detached := false


## A wing bought by a Swell: a node with a shape and no hexes on the board until it is attached.
static func create_unattached(wing_shape: WingShape) -> Wing:
	var node: Wing = load(SCENE_PATH).instantiate()
	node.shape = wing_shape
	node.name = wing_shape.shape_name.capitalize()
	return node


func configure(placed: PlacedWing) -> void:
	wing = placed
	shape = placed.shape
	# The node sits at the anchor so its hexes can be placed in wing-local space; height
	# belongs to each hex, not the wing.
	position = HexCoordinates.center_of(placed.anchor)
	_drawn_anchor = placed.anchor
	name = placed.shape.shape_name.capitalize()


func anchor() -> Vector2i:
	return wing.anchor


## Where the node stands, as against `anchor()`, where the wing now says it belongs. The board
## compares the two to know whether the node has to move; nothing else needs to ask.
func drawn_at() -> Vector2i:
	return _drawn_anchor


func carriable() -> Carriable:
	return $Carriable


## Readies the carriable for one carry. `origin_index` is the wing lifted, or -1 for one just
## bought. The grab hex is read in the shape's own unrotated frame, so a rotation in hand pivots
## on it the way a turning piece does; a bought wing has no hex on the board to grab, so its
## anchor lands on the target.
## https://github.com/snackpackgames/cosmicparade/issues/56
func begin_carry(state: RealmState, origin_index: int, grabbed: Vector2i) -> Carriable:
	_state = state
	_origin_index = origin_index
	_travelling = []
	_straddling = []
	displaced = []
	_detached = false
	var carriable_node := carriable()
	var rules: Array[CarryRule] = [WingAttachRule.new(state.geometry, shape)]
	carriable_node.configure(shape.offsets.duplicate(), shape.distinct_orientations, rules)
	carriable_node.grab_offset = Vector2i.ZERO
	if origin_index >= 0:
		var lifted := state.geometry.wings[origin_index]
		carriable_node.grab_offset = HexCoordinates.rotate(grabbed - lifted.anchor, -lifted.steps)
	_wire(carriable_node)
	return carriable_node


# Connected once however many carries this node sees.
func _wire(carriable_node: Carriable) -> void:
	if carriable_node.detached.is_connected(_on_detached):
		return
	carriable_node.detached.connect(_on_detached)
	carriable_node.held.connect(_on_held)
	carriable_node.committed.connect(_on_committed)
	carriable_node.restored.connect(_on_restored)


# Looked up rather than `@onready`, which never runs on a node kept out of the tree.
func _ghost() -> PrismStack:
	return $Ghost


## Takes the wing off the board with everything standing wholly on it. A piece straddling the
## seam is lifted off into `displaced` rather than forbidding the move: displacement, not a new
## constraint. A lift that would leave the board in two patches is refused and changes nothing --
## the realm asks first, so this is the guard that keeps a refusal from half-emptying the board.
func _on_detached() -> void:
	if _origin_index < 0 or not _state.geometry.can_lift_wing(_origin_index):
		return
	var lifted := _state.geometry.wings[_origin_index]
	_origin_anchor = lifted.anchor
	_origin_steps = lifted.steps
	var wing_hexes := lifted.hexes()
	_travelling = _state.placements_within(wing_hexes)
	for piece in _state.placements_touching(wing_hexes):
		if not _travelling.has(piece):
			_straddling.append(piece)
			displaced.append(piece)
	for piece in _travelling:
		_state.remove(piece)
	for piece in _straddling:
		_state.remove(piece)
	_state.geometry.lift_wing(_origin_index)
	_detached = true


# The ghost has no collision, so the cursor's ray never picks it.
func _on_held(held_hexes: Array[Vector2i], verdict: CarryVerdict) -> void:
	var tint := StandardMaterial3D.new()
	tint.albedo_color = BoardPiece.ALLOWED_TINT if verdict.allowed else BoardPiece.REFUSED_TINT
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost().draw(held_hexes, _state.zones(), tint, false)


## Attaches the wing and re-places what rode on it, the same nodes moved. Hexes are never lost:
## relocation is not a refund, so the board keeps the same count it had.
func _on_committed(
	_committed_hexes: Array[Vector2i], committed_orientation: int, origin: Vector2i
) -> void:
	_ghost().clear()
	if _origin_index >= 0 and not _detached:
		return
	if _set_down(committed_orientation, origin).is_empty():
		return
	for piece in _travelling:
		_carry_along(piece, origin, committed_orientation)
		_state.place(piece)
	_travelling.clear()
	_straddling.clear()
	_detached = false
	if _origin_index < 0:
		attached.emit(_state.geometry.wings.back())


## Cancel means nothing happened, so the straddlers go back too.
func _on_restored() -> void:
	_ghost().clear()
	if not _detached:
		return
	_state.geometry.reattach(_origin_steps, _origin_anchor)
	for piece in _travelling:
		_state.place(piece)
	for piece in _straddling:
		_state.place(piece)
	_travelling.clear()
	_straddling.clear()
	displaced.clear()
	_detached = false


# A wing lifted off the board is moved, and keeps its identity; one the realm has just bought has
# never been placed, so there is nothing to move and it is built where it lands.
func _set_down(steps: int, new_anchor: Vector2i) -> Array[Vector2i]:
	if _origin_index < 0:
		return _state.geometry.attach(shape, steps, new_anchor)
	return _state.geometry.reattach(steps, new_anchor)


# The same offsets relative to the wing, read in the shape's unrotated frame and laid down again
# in the new one: the ground turned, so what stands on it turns with it. The piece is re-posed,
# not replaced, so whatever it holds travels by identity (adr/0009).
func _carry_along(piece: BoardPiece, new_anchor: Vector2i, orientation: int) -> void:
	var hexes: Array[Vector2i] = []
	for hex in piece.hexes:
		var canonical := HexCoordinates.rotate(hex - _origin_anchor, -_origin_steps)
		hexes.append(new_anchor + HexCoordinates.rotate(canonical, orientation))
	var turned := posmod(piece.orientation + orientation - _origin_steps, 6)
	piece.set_pose(turned, hexes)
