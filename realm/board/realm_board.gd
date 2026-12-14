@tool
class_name RealmBoard
extends Node3D
## The realm board: a `Core` and one `Wing` per placed wing, holding one hex space per coordinate
## the board was given. The groups are for reading the tree and for hanging wing behaviour on
## (https://github.com/snackpackgames/cosmicparade/issues/178); they are not a second coordinate
## space. `_spaces` stays keyed by board coordinate and `hex_space` stays a lookup by it, so no
## rule can tell which node parents a space (`adr/0015`).
##
## `@tool` is here so the editor viewport is not empty. The board is generated from its radius
## rather than stored as a hex set (`adr/0015`), and a hex's height is derived from the influence
## zones on it rather than authored (`adr/0014`), so `realm.tscn` holds no hex nodes at all and
## there is nothing to frame a camera or a light against until the scene runs.
## The annotation stays on this node and off `Realm`, whose `_ready` places the Altar, configures
## the carry and connects six signals -- none of which belongs in the editor.
## https://github.com/snackpackgames/cosmicparade/issues/146

## Emitted once at the end of every `rebuild()` and every `set_layout()`, so whatever draws on the
## board can re-derive from the zones. https://github.com/snackpackgames/cosmicparade/issues/191
signal rebuilt

const HEX_SPACE := preload("res://realm/board/hex_space.tscn")
## The Mooring's pier hexes: a plank deck on posts, still a `HexSpace` to everything that reads the
## board. https://github.com/snackpackgames/cosmicparade/issues/285
const PIER_SPACE := preload("res://realm/board/pier_space.tscn")
const WING := preload("res://realm/board/wing.tscn")
const MOORING := preload("res://realm/board/mooring.tscn")

## Draws the board in the editor viewport. Editor-only in both directions: it does nothing at
## runtime, and the spaces it makes are never saved, because the scene must keep holding zero
## authored hexes or the preview could drift from what the runtime generates.
@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		if is_node_ready():
			_refresh_preview()

## Which core radius to preview. Framing against the concentric ceiling matters as much as
## against the opening board, and `adr/0015` caps that at `CORE_MAX_RADIUS`.
@export_range(1, RealmGeometry.CORE_MAX_RADIUS)
var preview_radius: int = RealmGeometry.CORE_START_RADIUS:
	set(value):
		preview_radius = value
		if is_node_ready():
			_refresh_preview()

var zones: Array[InfluenceZone] = []
## What colours each hex's lid and riser. Null draws no influence at all, so a board nobody handed
## a table to is plain stone. https://github.com/snackpackgames/cosmicparade/issues/186
var effect_table: InfluenceEffectTable

var _spaces: Dictionary[Vector2i, HexSpace] = {}
## Which node draws which wing, keyed by `PlacedWing` **object identity** and never by index:
## `RealmGeometry.lift_wing` removes from the middle of its list, so every later wing's index
## shifts down and index matching would hand one wing's hexes to another wing's node.
var _wing_nodes: Dictionary[PlacedWing, Wing] = {}
## The node that draws the Mooring's pier. Never retired: the pier can be moved but never removed,
## so while it is in hand its spaces go and its node stays.
var _mooring_node: Mooring
var _lid_material: ShaderMaterial
var _riser_material: ShaderMaterial
var _pier_deck_material: ShaderMaterial
var _pier_edge_material: StandardMaterial3D
var _cover_material: ShaderMaterial
var _influence_layers := BoardMaterial.LAYERS_ALL

@onready var _core: Node3D = %Core


func _ready() -> void:
	if Engine.is_editor_hint():
		_refresh_preview()


## Draws a layout: the core's hexes, the wings standing on the board, and the wing in hand, if
## any. One entry point, because the three answers have to agree -- which wings have nodes, which
## hexes have spaces, and which group parents each space -- and this is the only place all three
## meet.
##
## It takes lists rather than a `RealmGeometry` for two reasons. The board is a view of whatever
## it is handed, and a geometry can only express a disc plus legally-attached wings, while the
## board accepts any hex set. And the editor preview switches off by asking for nothing, which no
## geometry can say: `core_radius = 0` still yields the origin hex.
##
## The wing in hand is named so its node can be kept while its hexes are not: a carried wing
## looks exactly as it does today -- its spaces vanish for as long as it is held -- and what
## changes is only that the node it comes back as is the node it left as.
##
## Reconciliation costs the change and not the board: a space whose hex is still present stays
## the same node instance.
##
## The Mooring's pier, when given, is grouped under its own node, framed at its root as a wing is
## at its anchor. Null while the pier is in hand, and for a board with no Mooring.
## https://github.com/snackpackgames/cosmicparade/issues/59
## https://github.com/snackpackgames/cosmicparade/issues/243
##
## `lay_posts` is false for a caller that follows with `rebuild`, which lays them itself.
func set_layout(
	core: Array[Vector2i],
	wings: Array[PlacedWing],
	carried: PlacedWing,
	mooring: PlacedWing = null,
	lay_posts := true
) -> void:
	if _lid_material == null:
		_build_materials()
	var wanted: Dictionary[Vector2i, bool] = {}
	for hex in core:
		wanted[hex] = true
		_place_space(hex, _core, Vector2i.ZERO)
	for placed in wings:
		var node := _wing_node_for(placed)
		for hex in placed.hexes():
			wanted[hex] = true
			_place_space(hex, node, placed.anchor)
	if mooring != null:
		var pier := _mooring_node_for(mooring)
		for hex in mooring.hexes():
			wanted[hex] = true
			_place_space(hex, pier, mooring.anchor, true)
			(_spaces[hex] as PierSpace).configure_deck(mooring.steps)
	for hex: Vector2i in _spaces.keys():
		if not wanted.has(hex):
			_spaces[hex].queue_free()
			_spaces.erase(hex)
	_retire_wings_other_than(wings, carried)
	if lay_posts:
		_lay_pier_posts()
	rebuilt.emit()


## How many hex spaces are on the board. Grouping makes `get_child_count()` one-plus-a-wing-count
## rather than a count of hexes, so the assertions that prove a Swell or a lift moved ground on
## the board -- and not only in the geometry -- ask this instead.
func hexes() -> Array[Vector2i]:
	var held: Array[Vector2i] = []
	held.assign(_spaces.keys())
	return held


func space_count() -> int:
	return _spaces.size()


## Which node draws a wing, or null if the board has never been handed it. For wing behaviour to
## find its own node; **not** a way to ask whether a hex is on a wing, which `adr/0015` forbids
## and which this cannot answer -- it takes a wing and not a hex.
func wing_node(placed: PlacedWing) -> Wing:
	return _wing_nodes.get(placed)


## The node that draws the Mooring's pier, or null on a board that has never been handed one.
func mooring_node() -> Mooring:
	return _mooring_node


## Takes a node built elsewhere as the one that draws the pier, moved under the board if needed.
func adopt_mooring(node: Mooring) -> void:
	if node.get_parent() != self:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		add_child(node)
	_mooring_node = node


## Takes a node built elsewhere as the one that draws this wing: a wing bought by a Swell is a
## node for the whole carry before it is attached, and the node that lands is the node that was
## carried. Moved under the board if it is not there already.
func adopt_wing(node: Wing, placed: PlacedWing) -> void:
	if node.get_parent() != self:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		add_child(node)
	node.configure(placed)
	_wing_nodes[placed] = node


func rebuild(changed_hexes: Array[Vector2i]) -> void:
	for hex in changed_hexes:
		var space: HexSpace = _spaces.get(hex)
		if space != null:
			space.set_depth(Elevation.depth_at(hex, zones))
			_apply_influence(space, hex)
	_lay_pier_posts()
	rebuilt.emit()


## Which reading layers are drawn, set on both shared materials at once.
func set_influence_layers(mask: int) -> void:
	_influence_layers = mask
	if _lid_material == null:
		_build_materials()
	_lid_material.set_shader_parameter("influence_layers", mask)
	_riser_material.set_shader_parameter("influence_layers", mask)
	_cover_material.set_shader_parameter("influence_layers", mask)
	_pier_deck_material.set_shader_parameter("influence_layers", mask)


func influence_layers() -> int:
	return _influence_layers


## Shows the refusal mark on exactly these hexes and hides it everywhere else. Hexes with no
## space are skipped. https://github.com/snackpackgames/cosmicparade/issues/62
func mark_refused(hexes: Array[Vector2i]) -> void:
	for hex: Vector2i in _spaces:
		_spaces[hex].show_refusal(hexes.has(hex))


func refused_hexes() -> Array[Vector2i]:
	var hexes: Array[Vector2i] = []
	for hex: Vector2i in _spaces:
		if _spaces[hex].is_refused():
			hexes.append(hex)
	return hexes


func hex_space(hex: Vector2i) -> HexSpace:
	return _spaces.get(hex)


## Reconciles the preview with the exported settings, reusing the same `set_layout` the Swell
## path uses so a radius change costs work proportional to the hexes that arrived or left
## (https://github.com/snackpackgames/cosmicparade/issues/59). An empty realm has no influence,
## so every previewed hex sits at depth 0 -- the board is honestly flat, not merely unfinished.
## The preview draws the core only: a wing is sited by a player, so there is nothing to preview.
func _refresh_preview() -> void:
	if not Engine.is_editor_hint():
		return
	set_layout(_preview_hexes(), [] as Array[PlacedWing], null)


## The extent the preview draws: the core at the previewed radius, or nothing at all when the
## preview is switched off. Split from `_refresh_preview` so what the editor will show is
## testable, leaving the `Engine.is_editor_hint()` guard as the only line a test cannot reach.
func _preview_hexes() -> Array[Vector2i]:
	if not preview_in_editor:
		return [] as Array[Vector2i]
	var geometry := RealmGeometry.new()
	geometry.core_radius = preview_radius
	return geometry.hexes()


## One lid material and one riser material for the whole board, built once and handed to
## every space: the board is one continuous ground, and a material per hex would be one draw
## call per hex per face for no difference anyone could see.
func _build_materials() -> void:
	_lid_material = BoardMaterial.create_lid()
	_riser_material = BoardMaterial.create_riser()
	_cover_material = BoardMaterial.create_cover()
	_pier_deck_material = BoardMaterial.create_pier_deck()
	_pier_edge_material = BoardMaterial.create_pier_edge()
	for material: ShaderMaterial in [
		_lid_material, _riser_material, _cover_material, _pier_deck_material
	]:
		material.set_shader_parameter("influence_layers", _influence_layers)


## The node a wing is drawn as: made on first sight, matched by identity after that. A wing that
## moved brings its node with it, because `RealmGeometry.reattach` re-anchors the same object --
## which is the whole reason the node is keyed to the object rather than to a place.
func _wing_node_for(placed: PlacedWing) -> Wing:
	var node: Wing = _wing_nodes.get(placed)
	if node == null:
		node = WING.instantiate()
		add_child(node)
		node.configure(placed)
		_wing_nodes[placed] = node
	elif node.drawn_at() != placed.anchor:
		node.configure(placed)
		_reframe_spaces(node, placed.anchor)
	return node


## The pier's node, made on first sight if no node was adopted, and moved with the pier after that:
## a ring Swell pushes the pier out and a Move re-anchors it, both on the same `PlacedWing`.
func _mooring_node_for(placed: PlacedWing) -> Mooring:
	if _mooring_node == null:
		_mooring_node = MOORING.instantiate()
		add_child(_mooring_node)
		_mooring_node.configure(placed)
	else:
		# Configured every layout: a Move can turn the pier on the same root, and the ship turns
		# with it. Only a new root re-frames the spaces.
		var moved := _mooring_node.drawn_at() != placed.anchor
		_mooring_node.configure(placed)
		if moved:
			_reframe_spaces(_mooring_node, placed.anchor)
	return _mooring_node


# Every space a group still holds was measured from the anchor it has left. A relocation parks the
# group first, so usually it holds none -- but which hex a space is measured from is the board's to
# get right, and a stale frame is the one thing a player would see. The node holds whatever
# behaviour is given to it, so only its hex spaces are re-framed; anything else it carries is not
# measured from the anchor.
func _reframe_spaces(node: Node3D, anchor: Vector2i) -> void:
	for child in node.get_children():
		var space := child as HexSpace
		if space != null:
			_dress(space, anchor)


## Puts the space for one hex under the group that holds it, or leaves it where it is if it is
## already there -- which is what keeps a Swell costing the ring it added and not the board.
## The space comes from `hex_space.tscn`, and `add_child` comes first on purpose: it reaches its
## own mesh and collision shape through `@onready`, so neither `configure` nor `set_depth` can
## run before it is in the tree.
## https://github.com/snackpackgames/cosmicparade/issues/148
##
## A hex that changes kind -- the old pier root a ring Swell turns into core -- is a new node: a
## pier deck and a stone prism are different scenes, and a node keeps its scene for life.
func _place_space(hex: Vector2i, group: Node3D, frame: Vector2i, pier := false) -> void:
	var space: HexSpace = _spaces.get(hex)
	if space != null and (space is PierSpace) != pier:
		space.get_parent().remove_child(space)
		space.queue_free()
		_spaces.erase(hex)
		space = null
	if space != null and space.get_parent() == group:
		return
	if space == null:
		space = (PIER_SPACE if pier else HEX_SPACE).instantiate()
	else:
		# The same hex in a different group: it keeps its node and changes frame, so the one
		# thing that must not move is the only thing that does not.
		space.get_parent().remove_child(space)
	group.add_child(space)
	space.hex = hex
	_dress(space, frame)
	_spaces[hex] = space
	space.set_depth(Elevation.depth_at(hex, zones))
	_apply_influence(space, hex)


## Colours a hex by its first matched effect, at a strength that rises with depth. A bare hex, or
## a board with no table, shows none. https://github.com/snackpackgames/cosmicparade/issues/186
func _apply_influence(space: HexSpace, hex: Vector2i) -> void:
	if effect_table == null:
		space.show_influence(Color.BLACK, 0.0, false)
		return
	var resolution := Meld.resolve(hex, zones, effect_table)
	if resolution.matches.is_empty():
		space.show_influence(Color.BLACK, 0.0, false)
		return
	var first := resolution.matches[0]
	space.show_influence(
			first.effect.color, 0.55 + 0.1125 * first.intensity, resolution.at_ceiling)


## Frees the node of every wing the layout no longer names, and its spaces with it. The carried
## wing is spared because it is coming back: it is absent from `wings` for the whole carry, and
## freeing its node would mean the wing that lands is drawn by a different node than the one that
## was lifted -- which is the one thing keying nodes to wings was for.
##
## Membership is by identity, so parking the first of two wings disturbs only the first. By index
## it would free the node whose spaces `_spaces` still holds, and `hex_space` would answer with a
## freed object.
func _retire_wings_other_than(wings: Array[PlacedWing], carried: PlacedWing) -> void:
	var kept: Dictionary[PlacedWing, bool] = {}
	for placed in wings:
		kept[placed] = true
	if carried != null:
		kept[carried] = true
	for placed: PlacedWing in _wing_nodes.keys():
		if not kept.has(placed):
			_wing_nodes[placed].queue_free()
			_wing_nodes.erase(placed)


## The one place a space is handed its materials: the plank deck and its edge for a pier hex, the
## weathered lid and the cut riser for any other. Both `_place_space` and `_reframe_spaces` dress
## through here, so a re-framed pier hex never comes back in stone.
func _dress(space: HexSpace, frame: Vector2i) -> void:
	if space is PierSpace:
		space.configure(space.hex, _pier_deck_material, _pier_edge_material, frame, _cover_material)
	else:
		space.configure(space.hex, _lid_material, _riser_material, frame, _cover_material)


## Hands the Mooring the pier's deck heights and every hex's top, so it can stand its posts.
## Left alone while the pier is in hand: the old posts stay, faded out with the ship, until it
## lands.
func _lay_pier_posts() -> void:
	if _mooring_node == null:
		return
	var deck_tops: Dictionary[Vector2i, float] = {}
	for hex: Vector2i in _spaces.keys():
		var space := _spaces[hex] as PierSpace
		if space != null:
			deck_tops[hex] = space.top_height()
	if deck_tops.is_empty():
		return
	_mooring_node.post_material = _pier_edge_material
	var board_tops: Dictionary[Vector2i, float] = {}
	for hex: Vector2i in _spaces.keys():
		board_tops[hex] = (_spaces[hex] as HexSpace).top_height()
	_mooring_node.lay_posts(deck_tops, board_tops)
