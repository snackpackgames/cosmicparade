extends RefCounted
## PROTOTYPE (#222) -- throwaway. Placeholder materials and 8x8 glyphs. Each effect and trigger
## names the glyph of its vocabulary part (#216): an action glyph for an effect, an event glyph
## for a trigger. None of this is the real placeholder set (#227).

const DOMAIN_COLOURS := {
	"Mountain": Color(0.62, 0.5, 0.85),
	"Forest": Color(0.4, 0.78, 0.4),
	"Water": Color(0.35, 0.6, 0.95),
}

const CLAYS := {
	"ironstone": {
		"name": "Ironstone clay", "domains": ["Mountain"], "earth": Color(0.36, 0.2, 0.17),
		"effect": "Project Mountain influence onto adjacent spaces.", "effect_glyph": "project",
		"trigger": "Flips when a rival tile is placed adjacent.", "trigger_glyph": "placed",
	},
	"loam": {
		"name": "Forest loam", "domains": ["Forest"], "earth": Color(0.33, 0.25, 0.14),
		"effect": "Root each adjacent own tile.", "effect_glyph": "root",
		"trigger": "Flips when a meld forms within 2 steps.", "trigger_glyph": "meld",
	},
	"riverbed": {
		"name": "Riverbed clay", "domains": ["Water"], "earth": Color(0.42, 0.44, 0.48),
		"effect": "Flip one adjacent rival tile.", "effect_glyph": "flip",
		"trigger": "Flips when 3 or more Water tiles are present anywhere.", "trigger_glyph": "count",
	},
	"bog": {
		"name": "Bog clay (melded)", "domains": ["Forest", "Water"], "earth": Color(0.22, 0.27, 0.2),
		"effect": "Project Forest and Water influence within 2 steps.", "effect_glyph": "project",
		"trigger": "Flips when an adjacent tile flips.", "trigger_glyph": "flips",
	},
}

const GLAZES := {
	"cobalt": {
		"name": "Cobalt",
		"oxidation": {
			"look": "Bright cobalt blue", "colour": Color(0.15, 0.32, 0.8),
			"effect": "Flip each adjacent rival tile that differs from this tile's domain.",
			"effect_glyph": "flip",
			"trigger": "Flips when a burgeon forms adjacent.", "trigger_glyph": "burgeon",
		},
		"reduction": {
			"look": "Deep indigo cascade", "colour": Color(0.17, 0.15, 0.48),
			"effect": "Project this tile's domain influence within 2 steps.",
			"effect_glyph": "project",
			"trigger": "Flips when a rival tile is placed adjacent.", "trigger_glyph": "placed",
		},
	},
	"copper": {
		"name": "Copper",
		"oxidation": {
			"look": "Celadon green", "colour": Color(0.4, 0.7, 0.55),
			"effect": "Root this tile for each adjacent own tile.", "effect_glyph": "root",
			"trigger": "Flips when an adjacent tile flips.", "trigger_glyph": "flips",
		},
		"reduction": {
			"look": "Oxblood red", "colour": Color(0.6, 0.12, 0.14),
			"effect": "Flip one adjacent rival tile.", "effect_glyph": "flip",
			"trigger": "Flips when a meld forms adjacent.", "trigger_glyph": "meld",
		},
	},
	"iron": {
		"name": "Iron",
		"oxidation": {
			"look": "Amber honey", "colour": Color(0.78, 0.5, 0.14),
			"effect": "Project this tile's domain influence onto adjacent spaces.",
			"effect_glyph": "project",
			"trigger": "Flips when 2 or more rival tiles are adjacent.", "trigger_glyph": "count",
		},
		"reduction": {
			"look": "Tenmoku black", "colour": Color(0.1, 0.08, 0.07),
			"effect": "Root each adjacent tile that shares this tile's domain.",
			"effect_glyph": "root",
			"trigger": "Flips when a rival tile flips within 2 steps.", "trigger_glyph": "flips",
		},
	},
}

const LUSTRE := {
	"name": "Sap glow", "entity": "Moss Warden",
	"ability": "Project Forest influence onto adjacent spaces.", "glyph": "project",
}

const GLYPHS := {
	"flip": [
		"........",
		".XXXX...",
		".X..X...",
		".X.XXX..",
		"..XXX.X.",
		"...X..X.",
		"...XXXX.",
		"........",
	],
	"project": [
		"X..X..X.",
		".X.X.X..",
		"..XXX...",
		"XXXXXXX.",
		"..XXX...",
		".X.X.X..",
		"X..X..X.",
		"........",
	],
	"root": [
		"...XX...",
		"...XX...",
		"...XX...",
		"..XXXX..",
		".X.XX.X.",
		"X..XX..X",
		"..X..X..",
		".X....X.",
	],
	"placed": [
		"...XX...",
		"...XX...",
		"...XX...",
		".XXXXXX.",
		"..XXXX..",
		"...XX...",
		"........",
		"XXXXXXXX",
	],
	"flips": [
		"XXXX....",
		"XXXX....",
		"XXXX....",
		"XXXXXXXX",
		"....X..X",
		"....X..X",
		"....X..X",
		"....XXXX",
	],
	"meld": [
		"........",
		".XX.XX..",
		"X..X..X.",
		"X..X..X.",
		"X..X..X.",
		".XX.XX..",
		"........",
		"........",
	],
	"burgeon": [
		"...XX...",
		"..XXXX..",
		".XX..XX.",
		"...XX...",
		"..XXXX..",
		".XX..XX.",
		"X......X",
		"........",
	],
	"count": [
		"........",
		".XX..XX.",
		".XX..XX.",
		"........",
		"...XX...",
		"...XX...",
		"........",
		"........",
	],
	"star": [
		"...X....",
		"...X....",
		"XXXXXXX.",
		".XXXXX..",
		"..XXX...",
		".XX.XX..",
		"X.....X.",
		"........",
	],
	"moon": [
		"..XXX...",
		".XX.....",
		"XX......",
		"XX......",
		"XX......",
		".XX.....",
		"..XXX...",
		"........",
	],
}

static var _textures := {}


static func glyph(name: String) -> ImageTexture:
	if _textures.has(name):
		return _textures[name]
	var image := Image.create(8, 8, false, Image.FORMAT_L8)
	var rows: Array = GLYPHS[name]
	for y in 8:
		for x in 8:
			image.set_pixel(x, y, Color.WHITE if rows[y][x] == "X" else Color.BLACK)
	var texture := ImageTexture.create_from_image(image)
	_textures[name] = texture
	return texture


## The two faces of a tile config, as the UI would show them (describe() text).
static func describe(config: Dictionary) -> Dictionary:
	var clay: Dictionary = CLAYS[config["clay"]]
	var variant: Dictionary = GLAZES[config["glaze"]][config["atmosphere"]]
	var front := "Effect: %s\nTrigger: %s" % [variant["effect"], variant["trigger"]]
	if config["lustred"]:
		front += "\n✦ Lustre, %s (%s): %s" % [LUSTRE["name"], LUSTRE["entity"], LUSTRE["ability"]]
	return {
		"name": "%s · %s glaze, %s (%s)" % [
			clay["name"], GLAZES[config["glaze"]]["name"], config["atmosphere"], variant["look"]],
		"domains": " + ".join(PackedStringArray(clay["domains"])),
		"front": front,
		"back": "Effect: %s\nTrigger: %s" % [clay["effect"], clay["trigger"]],
	}
