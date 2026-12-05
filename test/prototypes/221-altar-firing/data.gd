extends RefCounted
## PROTOTYPE (#221) -- throwaway. Placeholder materials, plus the small UI helpers every variant
## shares. Effect and trigger text is written the way the vocabulary parts' describe() would
## produce it (#216); none of this is the real placeholder set (#227).

const DOMAIN_COLOURS := {
	"Mountain": Color(0.62, 0.5, 0.85),
	"Forest": Color(0.4, 0.78, 0.4),
	"Water": Color(0.35, 0.6, 0.95),
}

const CLAYS := {
	"ironstone": {
		"name": "Ironstone clay",
		"short": "Ironstone",
		"domains": ["Mountain"],
		"look": "Hard, dark iron-red body",
		"colour": Color(0.36, 0.2, 0.17),
		"effect": "Project Mountain influence onto adjacent spaces.",
		"trigger": "Flips when a rival tile is placed adjacent.",
	},
	"loam": {
		"name": "Forest loam",
		"short": "Loam",
		"domains": ["Forest"],
		"look": "Soft brown body flecked with root",
		"colour": Color(0.33, 0.25, 0.14),
		"effect": "Root each adjacent own tile.",
		"trigger": "Flips when a meld forms within 2 steps.",
	},
	"riverbed": {
		"name": "Riverbed clay",
		"short": "Riverbed",
		"domains": ["Water"],
		"look": "Pale grey, silky body",
		"colour": Color(0.4, 0.42, 0.46),
		"effect": "Flip one adjacent rival tile.",
		"trigger": "Flips when 3 or more Water tiles are present anywhere.",
	},
	"bog": {
		"name": "Bog clay (melded)",
		"short": "Bog",
		"domains": ["Forest", "Water"],
		"look": "Peaty body from a melded biome",
		"colour": Color(0.22, 0.27, 0.2),
		"effect": "Project Forest and Water influence within 2 steps.",
		"trigger": "Flips when an adjacent tile flips.",
	},
}

const GLAZES := {
	"cobalt": {
		"name": "Cobalt glaze",
		"short": "Cobalt",
		"mineral": "cobalt silt from below a waterfall",
		"oxidation": {
			"look": "Bright cobalt blue",
			"colour": Color(0.15, 0.32, 0.8),
			"effect": "Flip each adjacent rival tile that differs from this tile's domain.",
			"trigger": "Flips when a burgeon forms adjacent.",
		},
		"reduction": {
			"look": "Deep indigo cascade",
			"colour": Color(0.17, 0.15, 0.48),
			"effect": "Project this tile's domain influence within 2 steps.",
			"trigger": "Flips when a rival tile is placed adjacent.",
		},
	},
	"copper": {
		"name": "Copper glaze",
		"short": "Copper",
		"mineral": "copper ore",
		"oxidation": {
			"look": "Celadon green",
			"colour": Color(0.3, 0.62, 0.45),
			"effect": "Root this tile for each adjacent own tile.",
			"trigger": "Flips when an adjacent tile flips.",
		},
		"reduction": {
			"look": "Oxblood red",
			"colour": Color(0.6, 0.12, 0.14),
			"effect": "Flip one adjacent rival tile.",
			"trigger": "Flips when a meld forms adjacent.",
		},
	},
	"iron": {
		"name": "Iron glaze",
		"short": "Iron",
		"mineral": "iron-rich mountain grit",
		"oxidation": {
			"look": "Amber honey",
			"colour": Color(0.72, 0.45, 0.12),
			"effect": "Project this tile's domain influence onto adjacent spaces.",
			"trigger": "Flips when 2 or more rival tiles are adjacent.",
		},
		"reduction": {
			"look": "Tenmoku black",
			"colour": Color(0.12, 0.1, 0.09),
			"effect": "Root each adjacent tile that shares this tile's domain.",
			"trigger": "Flips when a rival tile flips within 2 steps.",
		},
	},
}

const FUELS := {
	"reed": {"name": "Dry reed", "atmosphere": "oxidation"},
	"pine": {"name": "Pine log", "atmosphere": "reduction"},
	"charcoal": {"name": "Charcoal", "atmosphere": "reduction"},
}

## The stand-in entity (#218): a name, a tiered lustre list and a fixed bond tier.
const ENTITY := {"name": "Moss Warden", "bond_tier": 1}

const LUSTRES := {
	"verdant": {
		"name": "Verdant sheen",
		"tier": 1,
		"ability": "Root each adjacent own Forest tile.",
	},
	"sap": {
		"name": "Sap glow",
		"tier": 1,
		"ability": "Project Forest influence onto adjacent spaces.",
	},
	"stay": {
		"name": "Warden's rest",
		"tier": 2,
		"ability": "Stay after the second flip, and manifest the Moss Warden.",
	},
}

const MUTED := Color(0.6, 0.6, 0.66)
const GOLD := Color(1.0, 0.84, 0.4)


static func clay_locked_reason(clay_id: String, shrines: Dictionary) -> String:
	var missing := PackedStringArray()
	for domain: String in CLAYS[clay_id]["domains"]:
		if shrines.get(domain, 0) < 1:
			missing.append(domain)
	if missing.is_empty():
		return ""
	return "Needs a %s shrine reaching the Altar" % " and a ".join(missing)


static func lustre_locked_reason(lustre_id: String) -> String:
	var tier: int = LUSTRES[lustre_id]["tier"]
	if tier <= ENTITY["bond_tier"]:
		return ""
	return "Needs bond tier %d with the %s" % [tier, ENTITY["name"]]


static func atmosphere_of(fuel_id: String) -> String:
	if fuel_id == "":
		return ""
	return FUELS[fuel_id]["atmosphere"]


## Both faces of the tile these choices would make. Any empty id leaves its part unknown.
static func faces(
		clay_id: String, glaze_id: String, atmosphere: String, lustre_id: String
) -> Dictionary:
	var front := {
		"title": "Front · glazed",
		"look": "pick a glaze",
		"colour": Color(0.25, 0.25, 0.3),
		"effect": "?",
		"trigger": "?",
		"lustre": "",
	}
	if glaze_id != "" and atmosphere != "":
		var variant: Dictionary = GLAZES[glaze_id][atmosphere]
		front["look"] = "%s (%s, %s)" % [variant["look"], GLAZES[glaze_id]["short"], atmosphere]
		front["colour"] = variant["colour"]
		front["effect"] = variant["effect"]
		front["trigger"] = variant["trigger"]
	elif glaze_id != "":
		front["look"] = "%s: the fuel's atmosphere picks the variant" % GLAZES[glaze_id]["name"]
		front["colour"] = GLAZES[glaze_id]["oxidation"]["colour"].darkened(0.4)
	if lustre_id != "":
		var lustre: Dictionary = LUSTRES[lustre_id]
		front["lustre"] = "%s (%s): %s" % [lustre["name"], ENTITY["name"], lustre["ability"]]
	var back := {
		"title": "Back · bare clay",
		"look": "pick a clay",
		"colour": Color(0.25, 0.25, 0.3),
		"effect": "?",
		"trigger": "?",
		"lustre": "",
	}
	var domains: Array = []
	if clay_id != "":
		var clay: Dictionary = CLAYS[clay_id]
		back["look"] = clay["look"]
		back["colour"] = clay["colour"]
		back["effect"] = clay["effect"]
		back["trigger"] = clay["trigger"]
		domains = clay["domains"]
	return {"front": front, "back": back, "domains": domains}


static func tile_faces(tile: Dictionary) -> Dictionary:
	return faces(tile["clay"], tile["glaze"], tile["atmosphere"], tile["lustre"])


static func tile_name(tile: Dictionary) -> String:
	var text := "%s · %s %s" % [
		CLAYS[tile["clay"]]["short"], GLAZES[tile["glaze"]]["short"], tile["atmosphere"]
	]
	if tile["lustre"] != "":
		text += " · ✦ " + LUSTRES[tile["lustre"]]["name"]
	return text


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
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if action.is_valid():
		node.pressed.connect(action)
	parent.add_child(node)
	return node


static func panel(colour: Color, radius := 10) -> PanelContainer:
	var node := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(12)
	node.add_theme_stylebox_override("panel", style)
	return node


## One face of a tile as a card: a colour band for its look, then effect, lustre and trigger.
static func face_card(face: Dictionary, domains: Array, width := 270.0) -> PanelContainer:
	var card := panel(Color(0.1, 0.1, 0.14))
	card.custom_minimum_size = Vector2(width, 0)
	var style: StyleBoxFlat = card.get_theme_stylebox("panel")
	style.set_border_width_all(3)
	style.border_color = face["colour"].lightened(0.25)
	if face["lustre"] != "":
		style.border_color = GOLD
		style.set_border_width_all(5)
	var box := VBoxContainer.new()
	card.add_child(box)
	label(box, face["title"], 17)
	var band := ColorRect.new()
	band.color = face["colour"]
	band.custom_minimum_size = Vector2(0, 34)
	box.add_child(band)
	label(box, face["look"], 13, MUTED)
	var counts := "?"
	if not domains.is_empty():
		counts = " + ".join(PackedStringArray(domains))
	label(box, "Counts as: " + counts, 13, MUTED)
	label(box, "Effect: " + face["effect"], 15)
	if face["lustre"] != "":
		label(box, "✦ Lustre: " + face["lustre"], 15, GOLD)
	label(box, "Flip trigger: " + face["trigger"], 15, Color(0.85, 0.9, 1.0))
	return card
