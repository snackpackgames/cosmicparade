extends RefCounted
## PROTOTYPE (#230) -- throwaway. The M3 placeholder roster (#227), the bag rules (#224, #227)
## and the small UI helpers every variant shares. A tile is its key: clay|glaze|atmosphere|lustre.

const MIN_SIZE := 12
const MAX_SIZE := 20
const COPY_CAP := 3
const SHORTLIST := 3

const DOMAIN_COLOURS := {
	"Forest": Color(0.35, 0.75, 0.35),
	"Flame": Color(0.95, 0.45, 0.15),
}
const CLAYS := {
	"moss": {"name": "Moss loam", "domains": ["Forest"]},
	"cinder": {"name": "Cinder clay", "domains": ["Flame"]},
	"ashwood": {"name": "Ashwood clay", "domains": ["Forest", "Flame"]},
}
const GLAZES := {
	"copper": {
		"name": "Copper",
		"oxidation": {"look": "Turquoise", "colour": Color(0.25, 0.7, 0.75)},
		"reduction": {"look": "Oxblood", "colour": Color(0.5, 0.08, 0.12)},
	},
	"iron": {
		"name": "Iron",
		"oxidation": {"look": "Amber", "colour": Color(0.8, 0.55, 0.15)},
		"reduction": {"look": "Tenmoku", "colour": Color(0.1, 0.08, 0.07)},
	},
	"cobalt": {
		"name": "Cobalt",
		"oxidation": {"look": "Blue", "colour": Color(0.15, 0.32, 0.85)},
		"reduction": {"look": "Indigo", "colour": Color(0.2, 0.15, 0.5)},
	},
}
const LUSTRES := {
	"sap": "Sap glow",
	"deep": "Deep roots",
	"grove": "Warden's grove",
}
const MUTED := Color(0.62, 0.62, 0.68)
const GOLD := Color(1.0, 0.84, 0.4)
const STATUS_COLOURS := {
	"ready": Color(0.5, 0.85, 0.5),
	"short": Color(1.0, 0.75, 0.3),
	"invalid": Color(1.0, 0.4, 0.4),
}


static func key(clay: String, glaze: String, atmosphere: String, lustre := "") -> String:
	return "|".join([clay, glaze, atmosphere, lustre])


static func parts(tile_key: String) -> Dictionary:
	var bits := tile_key.split("|")
	return {"clay": bits[0], "glaze": bits[1], "atmosphere": bits[2], "lustre": bits[3]}


## The key the copy cap counts by: lustre ignored (#224).
static func base(tile_key: String) -> String:
	var bits := tile_key.split("|")
	return "|".join([bits[0], bits[1], bits[2], ""])


static func name_of(tile_key: String) -> String:
	var tile := parts(tile_key)
	var glaze: Dictionary = GLAZES[tile["glaze"]]
	var text := "%s · %s %s" % [
		CLAYS[tile["clay"]]["name"], glaze["name"], glaze[tile["atmosphere"]]["look"]]
	if tile["lustre"] != "":
		text += " · ✦ " + LUSTRES[tile["lustre"]]
	return text


static func domains_of(tile_key: String) -> Array:
	return CLAYS[parts(tile_key)["clay"]]["domains"]


static func glaze_colour(tile_key: String) -> Color:
	var tile := parts(tile_key)
	return GLAZES[tile["glaze"]][tile["atmosphere"]]["colour"]


static func label(parent: Node, text: String, size := 15, colour := Color.WHITE) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", colour)
	if not parent is HBoxContainer:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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


## A tile seen face up, as the 3D tile reads (#222): glaze colour in the middle, a rim in the
## clay's domain colour (split for a melded clay), a gold star for a lustre, and a count.
static func swatch(tile_key: String, size: float, count := -1) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(size, size)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var domains := domains_of(tile_key)
	var rim := ColorRect.new()
	rim.color = DOMAIN_COLOURS[domains[0]]
	rim.size = Vector2(size, size)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rim)
	if domains.size() > 1:
		var half := ColorRect.new()
		half.color = DOMAIN_COLOURS[domains[1]]
		half.position = Vector2(size / 2.0, 0)
		half.size = Vector2(size / 2.0, size)
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(half)
	var inset := size * 0.14
	var face := ColorRect.new()
	face.color = glaze_colour(tile_key)
	face.position = Vector2(inset, inset)
	face.size = Vector2(size - inset * 2.0, size - inset * 2.0)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(face)
	if parts(tile_key)["lustre"] != "":
		var star := Label.new()
		star.text = "✦"
		star.add_theme_color_override("font_color", GOLD)
		star.add_theme_font_size_override("font_size", int(size * 0.3))
		star.position = Vector2(inset + 2, inset - 2)
		root.add_child(star)
	if count >= 0:
		var badge := Label.new()
		badge.text = "×%d" % count
		badge.add_theme_font_size_override("font_size", int(max(11.0, size * 0.22)))
		badge.add_theme_color_override("font_outline_color", Color.BLACK)
		badge.add_theme_constant_override("outline_size", 5)
		badge.position = Vector2(size * 0.5, size * 0.62)
		root.add_child(badge)
	return root


static func status_chip(parent: Node, status: Dictionary) -> Label:
	var text: String = {"ready": "Ready", "short": "Short", "invalid": "Invalid"}[status["state"]]
	return label(parent, text, 13, STATUS_COLOURS[status["state"]])
