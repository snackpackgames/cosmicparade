class_name GroundView
extends Node3D
## The parade ground on screen: one `ParadeSpace` per hex, one `FusionSpace` per square and
## triangle, and one `ParadeTile` per placed tile. It instances them and sets their state; each
## draws itself (adr/0019). `sync` shows the board as it stands; `play_event` shows one beat of a
## cascade on top of the last sync, so a log can be replayed before the view catches up.
## https://github.com/snackpackgames/cosmicparade/issues/357

const SPACE_SCENE := preload("res://parade/view/parade_space.tscn")
const FUSION_SCENE := preload("res://parade/view/fusion_space.tscn")
const TILE_SCENE := preload("res://parade/view/parade_tile.tscn")
## How long a "+N Name" label takes to rise and fade, whatever the beat.
const POPUP_SECONDS := 1.6
const POPUP_RISE := 1.6
const POPUP_COLOUR := Color("fff0a0")
const LIT_KINDS: Array[PageantEvent.Kind] = [
	PageantEvent.Kind.MELD_FORMED,
	PageantEvent.Kind.MELD_OF_THREE_FORMED,
	PageantEvent.Kind.BURGEON_FORMED,
]

## The colours a lit shape wears. The realm's table, unless one is set.
@export var effect_table: InfluenceEffectTable

var _board: ParadeBoard
var _spaces: Dictionary[Vector2i, ParadeSpace] = {}
var _fusions: Array[FusionSpace] = []
var _shapes_on: Dictionary[Vector2i, Array] = {}
var _tiles: Dictionary[Vector2i, ParadeTile] = {}
var _next: Dictionary[Vector2i, bool] = {}
var _preview_hexes: Dictionary[Vector2i, bool] = {}
var _preview_shapes: Array[ParadeShape] = []
var _refused: Dictionary[Vector2i, bool] = {}

@onready var _popups: Node3D = $Popups


func build(board: ParadeBoard) -> void:
	if effect_table == null:
		effect_table = load(InfluenceEffectTable.BOARD_PATH)
	for node in _spaces.values() + _fusions + _tiles.values():
		node.queue_free()
	_board = board
	_spaces.clear()
	_fusions.clear()
	_shapes_on.clear()
	_tiles.clear()
	for hex in board.hexes:
		var space: ParadeSpace = SPACE_SCENE.instantiate()
		space.hex = hex
		space.position = ParadeLattice.center_of(hex)
		add_child(space)
		_spaces[hex] = space
		_shapes_on[hex] = []
	for shape in board.shapes:
		var fusion: FusionSpace = FUSION_SCENE.instantiate()
		fusion.configure(shape)
		add_child(fusion)
		_fusions.append(fusion)
		for hex in shape.hexes:
			_shapes_on[hex].append(fusion)
	sync([] as Array[Vector2i])


## Shows the board as it stands, with `next_blight` marked as the blight's next step.
func sync(next_blight: Array[Vector2i]) -> void:
	_next.clear()
	for hex in next_blight:
		_next[hex] = true
	for hex in _spaces:
		_paint_space(hex, _board.is_blighted(hex), _board.has_blessing(hex))
	for fusion in _fusions:
		var held := RuleCascade.overlaps(_board, fusion.shape)
		_paint_fusion(fusion, held.has(true))
	for hex in _tiles.keys():
		if _board.tile_at(hex) == null:
			_take_tile(hex, 0.0)
	for placed in _board.tiles():
		if not _tiles.has(placed.hex):
			_add_tile(placed)
		_tiles[placed.hex].show_placed(placed)


## What a placement would light and cleanse; null clears it.
func show_preview(preview: PlacementPreview) -> void:
	_preview_hexes.clear()
	_preview_shapes = [] as Array[ParadeShape]
	if preview != null:
		for hex in preview.cleansed:
			_preview_hexes[hex] = true
		_preview_shapes = preview.shapes
	_repaint()


## The hexes the carry refuses, replacing the last set.
func mark_refused(hexes: Array[Vector2i]) -> void:
	_refused.clear()
	for hex in hexes:
		_refused[hex] = true
	_repaint()


func space_at(hex: Vector2i) -> ParadeSpace:
	return _spaces.get(hex)


func tile_node(hex: Vector2i) -> ParadeTile:
	return _tiles.get(hex)


func fusion_node(shape: ParadeShape) -> FusionSpace:
	for fusion in _fusions:
		if fusion.shape.hexes == shape.hexes:
			return fusion
	return null


## Shows one event of a cascade, taking `seconds` for anything that moves. Events with nothing to
## show are ignored.
func play_event(event: PageantEvent, seconds: float) -> void:
	match event.kind:
		PageantEvent.Kind.PLACED:
			if _tiles.has(event.hex):
				_take_tile(event.hex, 0.0)
			_add_tile(event.placed, event.front_up)
		PageantEvent.Kind.FLIPPED:
			if _tiles.has(event.hex):
				_tiles[event.hex].turn(event.front_up, seconds)
		PageantEvent.Kind.BLIGHTED:
			_paint_space(event.hex, true, _spaces[event.hex].blessed)
		PageantEvent.Kind.CLEANSED:
			_paint_space(event.hex, false, _spaces[event.hex].blessed)
		PageantEvent.Kind.RETURNED:
			_take_tile(event.hex, seconds)
		PageantEvent.Kind.BLESSED:
			_paint_space(event.hex, _spaces[event.hex].blighted, true)
		PageantEvent.Kind.PAID:
			_pop_label("+%d %s" % [event.amount, event.text], event)
		_:
			if event.kind in LIT_KINDS and event.shape != null:
				var fusion := fusion_node(event.shape)
				if fusion != null:
					_paint_fusion(fusion, true)


func _repaint() -> void:
	for hex in _spaces:
		_paint_space(hex, _spaces[hex].blighted, _spaces[hex].blessed)
	for fusion in _fusions:
		_paint_fusion(fusion, fusion.lit)


func _paint_space(hex: Vector2i, blighted: bool, blessed: bool) -> void:
	_spaces[hex].show_state(
		blighted, _next.has(hex), blessed, _preview_hexes.has(hex), _refused.has(hex)
	)
	for fusion: FusionSpace in _shapes_on[hex]:
		_paint_fusion(fusion, fusion.lit)


func _paint_fusion(fusion: FusionSpace, lit: bool) -> void:
	var all_blighted := true
	var domains: Dictionary[int, bool] = {}
	for hex in fusion.shape.hexes:
		all_blighted = all_blighted and _spaces[hex].blighted
		for domain in _board.domains_on(hex):
			domains[domain] = true
	var tint := FusionTint.of(Array(domains.keys(), TYPE_INT, "", null), effect_table)
	var previewed := false
	for shape in _preview_shapes:
		if shape.hexes == fusion.shape.hexes:
			previewed = true
	fusion.show_state(tint, lit, all_blighted, previewed)


func _add_tile(placed: PlacedTile, front_up: Variant = null) -> void:
	var tile: ParadeTile = TILE_SCENE.instantiate()
	tile.position = ParadeLattice.center_of(placed.hex)
	tile.show_placed(placed, front_up)
	add_child(tile)
	_tiles[placed.hex] = tile


func _take_tile(hex: Vector2i, seconds: float) -> void:
	var tile: ParadeTile = _tiles.get(hex)
	if tile == null:
		return
	_tiles.erase(hex)
	if seconds <= 0.0:
		tile.queue_free()
		return
	var tween := tile.create_tween()
	tween.tween_property(tile, "scale", Vector3.ONE * 0.01, seconds)
	tween.tween_callback(tile.queue_free)


func _pop_label(text: String, event: PageantEvent) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 56
	label.outline_size = 12
	label.modulate = POPUP_COLOUR
	label.no_depth_test = true
	var from := (
		FusionSpace.centre_of(event.shape) if event.shape != null
		else ParadeLattice.center_of(event.hex)
	)
	label.position = from + Vector3(0.0, 0.8, 0.0)
	_popups.add_child(label)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + POPUP_RISE, POPUP_SECONDS)
	tween.tween_property(label, "modulate:a", 0.0, POPUP_SECONDS * 0.6).set_delay(
		POPUP_SECONDS * 0.4
	)
	tween.chain().tween_callback(label.queue_free)
