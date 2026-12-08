class_name CabinetStyle
extends RefCounted
## The colours and small builders the cabinet screens share.

const GOLD := Color(1.0, 0.82, 0.38)
const MUTED := Color(0.65, 0.65, 0.72)
const STATE_COLOURS := {
	BagStatus.State.READY: Color(0.45, 0.85, 0.5),
	BagStatus.State.SHORT: Color(1.0, 0.7, 0.25),
	BagStatus.State.INVALID: Color(0.95, 0.4, 0.35),
}
const THUMBNAIL := preload("res://ui/tile_thumbnail/tile_thumbnail.tscn")


static func label(parent: Node, text: String, size := 14, colour := Color.WHITE) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", colour)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func panel(colour: Color, margin := 10) -> PanelContainer:
	var node := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(8)
	style.set_content_margin_all(margin)
	node.add_theme_stylebox_override("panel", style)
	return node


static func state_label(parent: Node, bag_status: BagStatus, size := 13) -> Label:
	return label(parent, bag_status.state_name(), size, STATE_COLOURS[bag_status.state])


## A shelf-sized thumbnail of `tile` under `parent`. The thumbnail draws once it is in the tree.
static func thumbnail(parent: Node, tile: Tile, edge := TileThumbnail.SHELF) -> TileThumbnail:
	var thumb: TileThumbnail = THUMBNAIL.instantiate()
	thumb.edge = edge
	parent.add_child(thumb)
	if thumb.is_node_ready():
		thumb.show_tile(tile)
	else:
		thumb.ready.connect(thumb.show_tile.bind(tile), CONNECT_ONE_SHOT)
	return thumb
