class_name Mooring
extends Node3D
## The Shipyard Mooring's pier, as a node: it groups the pier's hex spaces the way a `Wing` groups
## a wing's, draws the placeholder ship at its berth, and carries the pier. The pier is board, so
## like a wing it projects nothing and asks nothing of the ground. Unlike a wing it can never be
## removed, only moved, and its fixture moves with it.
## https://github.com/snackpackgames/cosmicparade/issues/243

## The berth the placeholder ship stands on, in the pier's unrotated frame: open water, never board.
const SHIP_BERTH := Vector2i(1, 1)
const SHIP_HEIGHT := 0.2
## How long the ship takes to fade out when its pier is lifted, and back in when it is set down.
const SHIP_FADE_SECONDS := 0.3

var mooring: PlacedWing

var _drawn_anchor: Vector2i
# Per-carry state, reset by `begin_carry`.
var _state: RealmState
var _origin_anchor := Vector2i.ZERO
var _origin_steps := 0
var _detached := false
var _ship_fade: Tween


func configure(placed: PlacedWing) -> void:
	mooring = placed
	# The node sits at the root so its hexes are placed in pier-local space, as a wing's are.
	position = HexCoordinates.center_of(placed.anchor)
	_drawn_anchor = placed.anchor
	var ship := $Ship as Node3D
	ship.position = (
		HexCoordinates.center_of(HexCoordinates.rotate(SHIP_BERTH, placed.steps))
		+ Vector3(0.0, SHIP_HEIGHT, 0.0)
	)
	var along := HexCoordinates.center_of(HexCoordinates.rotate(Vector2i(0, 1), placed.steps))
	ship.rotation = Vector3(0.0, atan2(along.x, along.z), 0.0)


## Where the node stands, as against where the pier now says it belongs.
func drawn_at() -> Vector2i:
	return _drawn_anchor


func carriable() -> Carriable:
	return $Carriable


## Readies the carriable for one carry, mirroring `Wing.begin_carry`. The grab hex is read in the
## shape's unrotated frame, so a rotation in hand pivots on it.
func begin_carry(state: RealmState, grabbed: Vector2i) -> Carriable:
	_state = state
	_detached = false
	var placed := state.geometry.mooring
	var carriable_node := carriable()
	var rules: Array[CarryRule] = [MooringAttachRule.new(state.geometry)]
	carriable_node.configure(
		placed.shape.offsets.duplicate(), placed.shape.distinct_orientations, rules
	)
	carriable_node.grab_offset = HexCoordinates.rotate(grabbed - placed.anchor, -placed.steps)
	_wire(carriable_node)
	return carriable_node


func _wire(carriable_node: Carriable) -> void:
	if carriable_node.detached.is_connected(_on_detached):
		return
	carriable_node.detached.connect(_on_detached)
	carriable_node.held.connect(_on_held)
	carriable_node.committed.connect(_on_committed)
	carriable_node.restored.connect(_on_restored)


func _ghost() -> PrismStack:
	return $Ghost


# The pier is a leaf, so it can always be lifted; its fixture leaves the board with it.
func _on_detached() -> void:
	var placed := _state.geometry.mooring
	_origin_anchor = placed.anchor
	_origin_steps = placed.steps
	if _state.geometry.lift_mooring().is_empty():
		return
	_state.follow_mooring()
	_detached = true
	_fade_ship(false)


func _on_held(held_hexes: Array[Vector2i], verdict: CarryVerdict) -> void:
	_ghost().draw_ghost(held_hexes, _state.zones(), verdict.allowed)


## Sets the pier down and stands the same fixture on it again: a pose change, never a new piece.
func _on_committed(
	_committed_hexes: Array[Vector2i], committed_orientation: int, origin: Vector2i
) -> void:
	_ghost().clear()
	if not _detached:
		return
	if _state.geometry.remoor(committed_orientation, origin).is_empty():
		return
	_state.follow_mooring()
	_detached = false
	_fade_ship(true)


## Cancel means nothing happened: the pier goes back where it was lifted from.
func _on_restored() -> void:
	_ghost().clear()
	if not _detached:
		return
	_state.geometry.remoor(_origin_steps, _origin_anchor)
	_state.follow_mooring()
	_detached = false
	_fade_ship(true)


# The ship has no berth while its pier is in hand, so it fades out on the lift and back in once the
# pier is down; the board re-poses it at the new berth while it is still faded.
func _fade_ship(shown: bool) -> void:
	var ship := $Ship as MeshInstance3D
	if _ship_fade != null:
		_ship_fade.kill()
	_ship_fade = create_tween()
	if shown:
		ship.visible = true
		_ship_fade.tween_property(ship, "transparency", 0.0, SHIP_FADE_SECONDS)
	else:
		_ship_fade.tween_property(ship, "transparency", 1.0, SHIP_FADE_SECONDS)
		_ship_fade.tween_callback(ship.hide)
