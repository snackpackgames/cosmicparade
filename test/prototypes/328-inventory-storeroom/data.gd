extends RefCounted
## PROTOTYPE (#328) -- throwaway. The Storeroom's placeholder set (#325) and the hex helpers every
## variant shares. A piece is its key; the storeroom is a count per key.

const BOARD_RADIUS := 4
const STARTING_SHRINE_CAPACITY := 2

## #325: 3 of each furniture piece and 2 plain shrines. Refill resets to this.
const PLACEHOLDER_SET := {"stool": 3, "bench": 3, "stone": 3, "shrine": 2}

const ORDER := ["stool", "bench", "stone", "shrine"]

const PIECES := {
	"stool":
	{
		"name": "Mushroom Stool",
		"kind": "Furniture",
		"domain": "Forest",
		"colour": Color(0.35, 0.75, 0.35),
		"footprint": [Vector2i(0, 0)],
		"criteria": [],
	},
	"bench":
	{
		"name": "Fern Bench",
		"kind": "Furniture",
		"domain": "Forest",
		"colour": Color(0.2, 0.6, 0.45),
		"footprint": [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)],
		"criteria": ["Domain influence: 2 or more", "Level footprint"],
	},
	"stone":
	{
		"name": "Standing Stone",
		"kind": "Furniture",
		"domain": "Stone",
		"colour": Color(0.62, 0.62, 0.7),
		"footprint": [Vector2i(0, 0)],
		"criteria": ["Board position: on the edge"],
	},
	"shrine":
	{
		"name": "Shrine",
		"kind": "Shrine",
		"domain": "From its offering",
		"colour": Color(0.95, 0.78, 0.3),
		"footprint": [Vector2i(0, 0)],
		"criteria": ["Shrine capacity"],
	},
}

const AXIAL_DIRECTIONS := [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]


static func rotated(offset: Vector2i, steps: int) -> Vector2i:
	var result := offset
	for i in posmod(steps, 6):
		result = Vector2i(-result.y, result.x + result.y)
	return result


static func footprint_at(key: String, hex: Vector2i, orientation: int) -> Array[Vector2i]:
	var hexes: Array[Vector2i] = []
	for offset in PIECES[key].footprint:
		hexes.append(hex + rotated(offset, orientation))
	return hexes


static func distance(hex: Vector2i) -> int:
	return (absi(hex.x) + absi(hex.y) + absi(hex.x + hex.y)) / 2


static func on_board(hex: Vector2i) -> bool:
	return distance(hex) <= BOARD_RADIUS


static func board_hexes() -> Array[Vector2i]:
	var hexes: Array[Vector2i] = []
	for q in range(-BOARD_RADIUS, BOARD_RADIUS + 1):
		for r in range(-BOARD_RADIUS, BOARD_RADIUS + 1):
			if on_board(Vector2i(q, r)):
				hexes.append(Vector2i(q, r))
	return hexes


static func hex_to_pixel(hex: Vector2i, size: float) -> Vector2:
	return Vector2(size * sqrt(3.0) * (hex.x + hex.y / 2.0), size * 1.5 * hex.y)


static func pixel_to_hex(point: Vector2, size: float) -> Vector2i:
	var q := (sqrt(3.0) / 3.0 * point.x - point.y / 3.0) / size
	var r := (2.0 / 3.0 * point.y) / size
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	var dq := absf(rq - q)
	var dr := absf(rr - r)
	var ds := absf(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


static func hex_polygon(centre: Vector2, size: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(60.0 * i - 30.0)
		points.append(centre + Vector2(cos(angle), sin(angle)) * size)
	return points


## Draws a piece's footprint, centred on `centre`, onto any canvas item.
static func draw_footprint(
	canvas: CanvasItem, key: String, centre: Vector2, size: float, dimmed := false
) -> void:
	var colour: Color = PIECES[key].colour
	if dimmed:
		colour = colour.darkened(0.6)
	for offset in PIECES[key].footprint:
		var point := centre + hex_to_pixel(offset, size)
		canvas.draw_colored_polygon(hex_polygon(point, size * 0.95), colour)
		var outline := hex_polygon(point, size * 0.95)
		outline.append(outline[0])
		canvas.draw_polyline(outline, colour.darkened(0.4), 1.0)


## A small control that draws a footprint glyph, for the variants' rows and cards.
static func glyph(key: String, box: Vector2, hex_size: float, dimmed := false) -> Control:
	var control := Control.new()
	control.custom_minimum_size = box
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.draw.connect(
		func() -> void: draw_footprint(control, key, box / 2.0, hex_size, dimmed)
	)
	return control


static func label(text: String, font_size := 16, colour := Color.WHITE) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", colour)
	return result


static func panel(colour: Color, radius := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(10)
	return style
