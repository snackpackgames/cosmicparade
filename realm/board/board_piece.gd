class_name BoardPiece
extends Node3D
## One thing standing on (or carried over) the realm board, built from a `PieceDefinition` recipe
## with one component child per capability the recipe names. Capability is having the child,
## looked up by its fixed name; nothing here asks what kind of piece it is. Furniture, shrines and
## the Altar are all board pieces.
## https://github.com/snackpackgames/cosmicparade/issues/74
## https://github.com/snackpackgames/cosmicparade/issues/127
##
## Its components only answer and announce; the piece reacts to the carriable's signals and is the
## one that writes to the state.

const CARRIABLE := &"Carriable"
const PROJECTOR := &"InfluenceProjector"
const VESSEL := &"Vessel"
const READER := &"InfluenceReader"

const FURNITURE_LAYER := 2

const SCENE_PATH := "res://realm/board/board_piece.tscn"

## One placed-piece material shared by every piece, built on first draw.
static var _material: ShaderMaterial

var definition: PieceDefinition
var orientation := 0
var hexes: Array[Vector2i] = []

var _state: RealmState
# The recipe's anchor, kept at construction so nothing reads the spec back afterwards.
var _anchor := Vector2i.ZERO
# The recipe's placement criteria, kept for the same reason.
var _criteria: Array[PlacementCriterion] = []


## Not added to the tree: every answer works without it. The vessel is built before the
## projector, so a projector reading a vessel is handed this piece's own.
static func create(piece_definition: PieceDefinition, state: RealmState) -> BoardPiece:
	var piece: BoardPiece = load(SCENE_PATH).instantiate()
	piece.definition = piece_definition
	piece._state = state
	var vessel_node: Vessel = null
	if piece_definition.vessel != null:
		vessel_node = Vessel.new()
		piece._add_component(vessel_node, VESSEL)
	if piece_definition.projection != null:
		var projector_node := InfluenceProjector.new()
		projector_node.configure(piece_definition.projection, vessel_node)
		piece._add_component(projector_node, PROJECTOR)
	if piece_definition.reading != null:
		piece._add_component(InfluenceReader.new(), READER)
	var spec := piece_definition.carriable
	if spec != null:
		piece._anchor = spec.anchor
		piece._criteria = spec.criteria
		var carriable_node := Carriable.new()
		var rules: Array[CarryRule] = [SitingRule.new(state, piece._criteria, piece)]
		carriable_node.configure(Footprint.offsets_for(spec.shape), spec.orientation_count, rules)
		piece._add_component(carriable_node, CARRIABLE)
		carriable_node.detached.connect(piece._on_detached)
		carriable_node.held.connect(piece._on_held)
		carriable_node.committed.connect(piece._on_committed)
		carriable_node.restored.connect(piece._on_restored)
	return piece


func carriable() -> Carriable:
	return get_node_or_null(NodePath(CARRIABLE))


func projector() -> InfluenceProjector:
	return get_node_or_null(NodePath(PROJECTOR))


func vessel() -> Vessel:
	return get_node_or_null(NodePath(VESSEL))


func reader() -> InfluenceReader:
	return get_node_or_null(NodePath(READER))


## The ring verbs the recipe offers, in order: a copy, empty for a piece with no spec.
func actions() -> Array[StringName]:
	if definition == null or definition.actions == null:
		return []
	return definition.actions.actions.duplicate()


## Null for a piece that projects nothing, never an empty zone: the depth tally counts zones.
## https://github.com/snackpackgames/cosmicparade/issues/37
func zone_over(occupied: Array[Vector2i]) -> InfluenceZone:
	var projector_node := projector()
	if projector_node == null:
		return null
	return projector_node.zone_over(occupied)


func zone() -> InfluenceZone:
	return zone_over(hexes)


## Derived from having hexes and from nothing else: a piece built for a lift from inventory has
## none until a commit gives it some.
## https://github.com/snackpackgames/cosmicparade/issues/127
func stands_on_the_board() -> bool:
	return not hexes.is_empty()


## Writes nothing to the state; the caller (or a carriable handler) does that.
func set_pose(new_orientation: int, new_hexes: Array[Vector2i]) -> void:
	orientation = new_orientation
	hexes = new_hexes


## The gates the recipe puts on where this piece may stand; empty for a piece with no carriable.
func criteria() -> Array[PlacementCriterion]:
	return _criteria


## Where on its own footprint the piece is taken hold of: the shape offset standing on `hex`, or
## the recipe's anchor for a piece that is not on the board (or has no footprint to index).
## https://github.com/snackpackgames/cosmicparade/issues/131
func grab_offset_at(hex: Vector2i) -> Vector2i:
	var index := hexes.find(hex)
	if index == -1 or carriable() == null:
		return _anchor
	return carriable().offsets[index]


## Placed: solid, on the furniture layer (adr/0001).
func redraw(zones: Array[InfluenceZone]) -> void:
	if not definition.draws_body:
		_prism_stack().clear()
		return
	if _material == null:
		_material = BoardMaterial.create()
	_prism_stack().collision_layer = FURNITURE_LAYER
	_prism_stack().draw(hexes, zones, _material, true)
	_place_vessel()


## Draws nothing, for a piece that is neither on the board nor in hand: one lifted off with a
## wing for the length of the carry.
func clear_drawing() -> void:
	_prism_stack().clear()


# The vessel draws its own fruit; the piece only tells it where the top of its prism is.
func _place_vessel() -> void:
	var vessel_node := vessel()
	if vessel_node != null:
		vessel_node.place_at(_prism_stack().top())


func _add_component(component: Node, component_name: StringName) -> void:
	component.name = component_name
	add_child(component)


# Looked up rather than `@onready`, which never runs on a piece kept out of the tree.
func _prism_stack() -> PrismStack:
	return $Prisms


## Taken off the board only when it is standing there; a piece built for a lift from inventory
## is on no board to leave. It keeps its own hexes either way, which is what makes `restored`
## free: the pose it was lifted from is still written on it.
## https://github.com/snackpackgames/cosmicparade/issues/127
func _on_detached() -> void:
	if stands_on_the_board():
		_state.remove(self)


# The ghost has no collision, so the cursor's ray never picks it, and it stands at the height
# the board will have with its own zone on it.
func _on_held(held_hexes: Array[Vector2i], verdict: CarryVerdict) -> void:
	var zones := _state.zones()
	var own := zone_over(held_hexes)
	if own != null:
		zones.append(own)
	_prism_stack().collision_layer = 0
	_prism_stack().draw_ghost(held_hexes, zones, verdict.allowed)
	_place_vessel()
	var projector_node := projector()
	if projector_node != null:
		projector_node.show_spill(held_hexes, _state.geometry)


## A pose change on this same node, never a replacement, so whatever per-placement state it holds
## travels by identity and a fed vessel stays fed (adr/0009). One path for every piece type.
## https://github.com/snackpackgames/cosmicparade/issues/131
func _on_committed(
	committed_hexes: Array[Vector2i], committed_orientation: int, _origin: Vector2i
) -> void:
	set_pose(committed_orientation, committed_hexes)
	_state.place(self)
	_clear_spill()


## Puts it back exactly as it was lifted, which is unchanged. Nothing to write for a piece that
## was never on the board.
func _on_restored() -> void:
	if stands_on_the_board():
		_state.place(self)
	_clear_spill()


func _clear_spill() -> void:
	var projector_node := projector()
	if projector_node != null:
		projector_node.clear_spill()
