extends RefCounted
## PROTOTYPE (#256) -- throwaway. The mock realm, the placeholder spirits and gifts, and the bond
## ladder decided on #255: tiers at 0 / 100 / 300 points, gifts worth 10 / 25 / 50 by taste.

const LADDER := [0, 100, 300]
const GIFT_POINTS := {"neutral": 10, "liked": 25, "loved": 50}
const TASTE_MARKS := {"neutral": "·", "liked": "♡", "loved": "♥"}
const ROMAN := ["", "I", "II", "III"]
const DOMAIN_COLOURS := {
	"Forest": Color(0.24, 0.5, 0.24),
	"Wetland": Color(0.2, 0.42, 0.55),
	"Flame": Color(0.72, 0.34, 0.16),
	"Grassland": Color(0.5, 0.56, 0.3),
}
const MUTED := Color(0.65, 0.65, 0.72)
const GOLD := Color(1.0, 0.82, 0.38)
const VISIT_COLOUR := Color(0.45, 0.9, 0.6)
const SUMMON_COLOUR := Color(1.0, 0.8, 0.35)
const OUTLINE_COLOUR := Color(0.8, 0.85, 1.0)
const SHRINES := {"west": Vector2i(-2, 1), "east": Vector2i(2, -1)}
const ALTAR := Vector2i(0, 0)
const RADIUS := 3


static func realm_hexes() -> Array:
	var result := []
	for q in range(-RADIUS, RADIUS + 1):
		for r in range(-RADIUS, RADIUS + 1):
			if distance(Vector2i.ZERO, Vector2i(q, r)) <= RADIUS:
				result.append(Vector2i(q, r))
	return result


static func distance(a: Vector2i, b: Vector2i) -> int:
	var delta := a - b
	@warning_ignore("integer_division")
	return (absi(delta.x) + absi(delta.y) + absi(delta.x + delta.y)) / 2


static func neighbours(hex: Vector2i) -> Array:
	var result := []
	for step: Vector2i in [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0),
			Vector2i(-1, 1), Vector2i(0, 1)]:
		result.append(hex + step)
	return result


static func domain_of(hex: Vector2i) -> String:
	if hex.y <= -2 and hex.x >= -1 and hex.x <= 1:
		return "Flame"
	if hex.x <= -1:
		return "Forest"
	if hex.x >= 2 or (hex.x == 1 and hex.y <= -1):
		return "Wetland"
	return "Grassland"


## Height in levels, standing in for burgeoned ground (adr/0014): Flame stands tallest, Forest
## one step up, Wetland and Grassland low.
static func level_of(hex: Vector2i) -> int:
	match domain_of(hex):
		"Flame":
			return 2
		"Forest":
			return 1 if (hex.x + hex.y) % 2 == 0 else 2
		_:
			return 0


static func top_y(hex: Vector2i) -> float:
	return 0.2 + level_of(hex) * 0.3


static func centre(hex: Vector2i) -> Vector3:
	return Vector3(1.5 * hex.x, top_y(hex), sqrt(3.0) * (hex.y + hex.x * 0.5))


static func hex_at(point: Vector3) -> Vector2i:
	var q := point.x / 1.5
	var r := point.z / sqrt(3.0) - q * 0.5
	var cube_s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(cube_s)
	if absf(rq - q) > absf(rr - r) and absf(rq - q) > absf(rs - cube_s):
		rq = -rr - rs
	elif absf(rr - r) > absf(rs - cube_s):
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


static func tier_of(points: int) -> int:
	var tier := 0
	for threshold: int in LADDER:
		if points >= threshold:
			tier += 1
	return tier


static func progress(points: int) -> float:
	var tier := tier_of(points)
	if tier >= LADDER.size():
		return 1.0
	return float(points - LADDER[tier - 1]) / float(LADDER[tier] - LADDER[tier - 1])


static func spirits() -> Array:
	return [
		{
			"name": "Moss Warden", "state": "visiting", "home": SHRINES["west"],
			"likes": "Forest", "points": 135, "parades_left": 0, "gifted": false,
			"lustred": 0, "colour": Color(0.45, 0.8, 0.4),
			"tastes": {"Moon Lily": "liked", "Sun Daisy": "loved", "Ember Bloom": "neutral"},
			"known": {"Moon Lily": true},
		},
		{
			"name": "Ember Kit", "state": "summoned", "home": ALTAR,
			"likes": "Flame", "points": 20, "parades_left": 2, "gifted": false,
			"lustred": 0, "colour": Color(0.95, 0.5, 0.2),
			"tastes": {"Moon Lily": "neutral", "Sun Daisy": "liked", "Ember Bloom": "loved"},
			"known": {},
		},
		{
			"name": "Reed Heron", "state": "outline", "home": SHRINES["east"],
			"likes": "Wetland", "points": 0, "parades_left": 0, "gifted": false,
			"lustred": 0, "colour": Color(0.55, 0.75, 0.95),
			"tastes": {"Moon Lily": "loved", "Sun Daisy": "neutral", "Ember Bloom": "neutral"},
			"known": {},
		},
	]


static func state_text(spirit: Dictionary) -> String:
	match spirit["state"]:
		"visiting":
			return "Visiting"
		"summoned":
			return "Summoned · %d parades left" % spirit["parades_left"]
		"outline":
			return "Not yet met"
	return "Away"


static func state_colour(spirit: Dictionary) -> Color:
	match spirit["state"]:
		"visiting":
			return VISIT_COLOUR
		"summoned":
			return SUMMON_COLOUR
	return OUTLINE_COLOUR


static func label(parent: Node, text: String, size := 15, colour := Color.WHITE) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", colour)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func button(parent: Node, text: String, action: Callable, disabled := false) -> Button:
	var node := Button.new()
	node.text = text
	node.disabled = disabled
	if action.is_valid():
		node.pressed.connect(action)
	parent.add_child(node)
	return node


static func panel(colour: Color, radius := 10, margin := 12) -> PanelContainer:
	var node := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	node.add_theme_stylebox_override("panel", style)
	return node


static func bond_bar(parent: Node, points: int, width := 200.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.01
	bar.value = progress(points)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, 12)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bar)
	return bar


static func material(colour: Color, alpha := 1.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(colour, alpha)
	if alpha < 1.0:
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return result
