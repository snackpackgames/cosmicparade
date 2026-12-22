class_name TileRow
extends Button
## One tile as the pageant's sidebar lists it: a thumbnail, its domains, the face that counts, and
## the other face in grey. Every rule line comes from the rule's own `describe()`, so the row never
## words a rule itself.
## https://github.com/snackpackgames/cosmicparade/issues/357

const THUMBNAIL_EDGE := 64
const TEXT_WIDTH := 330
const GREY := Color(0.6, 0.6, 0.62)
const MARGIN := 6

var _thumbnail: TileThumbnail = preload("res://ui/tile_thumbnail/tile_thumbnail.tscn").instantiate()
var _lines := VBoxContainer.new()
var _tile: Tile
var _front := true


func _init() -> void:
	var layout := HBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = MARGIN
	layout.offset_top = MARGIN
	layout.add_theme_constant_override("separation", 8)
	add_child(layout)
	_thumbnail.edge = THUMBNAIL_EDGE
	layout.add_child(_thumbnail)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override("separation", 2)
	layout.add_child(_lines)


func _ready() -> void:
	if _tile != null:
		_thumbnail.show_tile(_tile, _front)


## A drawn tile: its front counts.
func show_tile(tile: Tile) -> void:
	_show(tile, true, [] as Array[String])


## A placed tile: the face showing first, then the other in grey, then its state.
func show_placed(placed: PlacedTile, charges: int) -> void:
	var state: Array[String] = ["Flipped %d of 2" % placed.flips]
	if charges > 0:
		state.append("Shield %d" % charges)
	if placed.boosted:
		state.append("Blessed")
	_show(placed.tile, placed.front_up, state)


## Every line, top to bottom, grey or not.
func lines() -> PackedStringArray:
	var result := PackedStringArray()
	for label: Label in _lines.get_children():
		if not label.is_queued_for_deletion():
			result.append(label.text)
	return result


func grey_lines() -> PackedStringArray:
	var result := PackedStringArray()
	for label: Label in _lines.get_children():
		if not label.is_queued_for_deletion() and label.has_theme_color_override("font_color"):
			result.append(label.text)
	return result


func _show(tile: Tile, front: bool, state: Array[String]) -> void:
	_tile = tile
	_front = front
	for child in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	_add(tile.clay.domain_names(), false)
	var front_lines := [tile.front_effect().describe(), tile.front_trigger().describe()]
	if tile.lustre != null:
		front_lines.append("✦ %s: %s" % [tile.lustre.lustre_name, tile.lustre.describe()])
	var back_lines := [tile.back_effect().describe(), tile.back_trigger().describe()]
	for line: String in (front_lines if front else back_lines):
		_add(line, false)
	for line: String in (back_lines if front else front_lines):
		_add(line, true)
	for line in state:
		_add(line, false)
	if is_node_ready():
		_thumbnail.show_tile(tile, front)
	custom_minimum_size = Vector2(
		0, maxf(THUMBNAIL_EDGE, _lines.get_combined_minimum_size().y) + MARGIN * 2
	)


func _add(text: String, grey: bool) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if grey:
		label.add_theme_color_override("font_color", GREY)
	_lines.add_child(label)
