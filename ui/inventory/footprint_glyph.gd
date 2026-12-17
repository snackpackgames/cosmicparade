class_name FootprintGlyph
extends Control
## A small flat drawing of a piece's footprint, one hex per hex it occupies, for the Inventory's
## cards and detail pane. It draws its own hexes (`adr/0019`) and reads only the authored shape.
## The look is a placeholder.
## https://github.com/snackpackgames/cosmicparade/issues/334

const FILL := Color(0.55, 0.5, 0.8)
const EDGE := Color(0.9, 0.88, 1.0)
const MARGIN := 4.0

var _hexes: Array[Vector2i] = [Vector2i.ZERO]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(72, 56)


func show_piece(definition: PieceDefinition) -> void:
	var shape := Footprint.Shape.SINGLE
	if definition.carriable != null:
		shape = definition.carriable.shape
	_hexes = Footprint.offsets_for(shape)
	queue_redraw()


func hex_count() -> int:
	return _hexes.size()


func _draw() -> void:
	var centres: Array[Vector2] = []
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for hex in _hexes:
		var centre := HexCoordinates.center_of(hex)
		var flat := Vector2(centre.x, centre.z)
		centres.append(flat)
		low = low.min(flat)
		high = high.max(flat)
	# One circumradius of room on every side, so the outer hexes fit whole.
	var extent := high - low + Vector2.ONE * 2.0 * HexCoordinates.CIRCUMRADIUS
	var room := size - Vector2.ONE * 2.0 * MARGIN
	var scale_by := minf(room.x / extent.x, room.y / extent.y)
	var middle := (low + high) / 2.0
	for flat in centres:
		var points := PackedVector2Array()
		for corner in HexCoordinates.corner_offsets():
			points.append(size / 2.0 + (flat - middle + Vector2(corner.x, corner.z)) * scale_by)
		draw_colored_polygon(points, FILL)
		points.append(points[0])
		draw_polyline(points, EDGE, 1.5)
