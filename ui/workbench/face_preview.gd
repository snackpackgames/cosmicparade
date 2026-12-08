class_name FacePreview
extends VBoxContainer
## One face of a tile: its thumbnail and its text, in a fixed order. Every rule line comes from the
## rule's own `describe()`, so the preview never words a rule itself.
## https://github.com/snackpackgames/cosmicparade/issues/240

@onready var _thumbnail: TileThumbnail = $TileThumbnail
@onready var _lines: VBoxContainer = $Lines


func show_face(tile: Tile, front: bool) -> void:
	_thumbnail.show_tile(tile, front)
	for child in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	for line in _text_for(tile, front):
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(TileThumbnail.WORKBENCH, 0)
		_lines.add_child(label)


## The text lines shown, top to bottom.
func lines() -> PackedStringArray:
	var result := PackedStringArray()
	for label: Label in _lines.get_children():
		result.append(label.text)
	return result


func _text_for(tile: Tile, front: bool) -> PackedStringArray:
	var result := PackedStringArray()
	if front:
		result.append("%s %s" % [tile.glaze.glaze_name, tile.variant().look_name])
	else:
		result.append(tile.clay.clay_name)
	result.append("Counts as " + tile.clay.domain_names())
	if front:
		result.append(tile.front_effect().describe())
		if tile.lustre != null:
			result.append("✦ %s: %s" % [tile.lustre.lustre_name, tile.lustre.describe()])
		result.append(tile.front_trigger().describe())
	else:
		result.append(tile.back_effect().describe())
		result.append(tile.back_trigger().describe())
	return result
