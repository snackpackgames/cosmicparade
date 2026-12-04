class_name TerrainReadout
extends CanvasLayer
## DEBUG ONLY. Why the terrain under the cursor is what it is: whether the hex is biome ground,
## its region's interior size, and for every boundary seam each feature in table order -- won,
## qualifies but lost on order, won from the other side, or the first condition that failed. It
## shows the verdicts, inputs and the match, never the rendered result, and reads `board.zones`:
## the board as drawn, carry preview included. PLACEHOLDER LAYOUT: a single Label below
## `MeldReadout`'s. `text()` returns what is displayed.
## https://github.com/snackpackgames/cosmicparade/issues/192

const NOTHING_COVERS := "  nothing covers this hex"
const MARGIN := 16.0
const WIDTH := 420.0
const HEIGHT := 200.0

@export var board: RealmBoard
@export var cursor: HexCursor

var _lines: Array[String] = []
var _label: Label
var _effects: InfluenceEffectTable
var _features: TerrainFeatureTable
var _hex := Vector2i.ZERO


func _ready() -> void:
	visible = OS.is_debug_build()
	_ensure_label()
	if cursor != null:
		cursor.targeted_hex_changed.connect(refresh)
	if board != null:
		board.rebuilt.connect(_on_rebuilt)


## Recomposes every line from the board's current zones and keeps none of them.
func refresh(hex: Vector2i) -> void:
	_hex = hex
	_lines = _compose(hex)
	_ensure_label()
	_label.text = text()


## What is currently displayed, one line per fact.
func text() -> String:
	return "\n".join(_lines)


func _on_rebuilt() -> void:
	refresh(_hex)


func _compose(hex: Vector2i) -> Array[String]:
	_load_tables()
	var lines: Array[String] = ["hex (%d, %d)" % [hex.x, hex.y]]
	var hexes := board.hexes()
	var ground := TerrainDerivation.biome_ground(hexes, board.zones, _effects)
	lines.append("biome ground: %s" % ("yes" if ground.has(hex) else "no"))
	var region := _region_of(hex, hexes)
	if region == null:
		lines.append("region interior: -")
		lines.append(NOTHING_COVERS)
		return lines
	lines.append("region interior: %d" % region.interior().size())
	var sites := TerrainDerivation.sites(hexes, board.zones, _effects, _features)
	for seam in TerrainDerivation.seams_from(hex, hexes, board.zones, _effects):
		lines.append(_seam_line(seam))
		var won := _site_for(sites, seam)
		for feature in _features.features:
			lines.append(_feature_line(feature, seam, won))
	return lines


func _region_of(hex: Vector2i, hexes: Array[Vector2i]) -> MeldRegion:
	for region in Meld.regions_on(hexes, board.zones, _effects):
		if region.contains(hex):
			return region
	return null


func _site_for(sites: Array[FeatureSite], seam: SeamContext) -> FeatureSite:
	var seam_key := _key(seam.inside, seam.outside)
	for site in sites:
		if site.key == seam_key:
			return site
	return null


func _seam_line(seam: SeamContext) -> String:
	var drop := "drop %d" % (seam.inside_depth - seam.outside_depth)
	if not seam.outside_on_board:
		drop = "void"
	var outside: Array[String] = []
	for domain: Domain.Kind in Domain.Kind.values():
		var count: int = seam.outside_counts.get(domain, 0)
		if count > 0:
			outside.append("%s %d" % [(Domain.Kind.find_key(domain) as String).capitalize(), count])
	return "seam -> (%d, %d)  %s  outside: %s" % [
		seam.outside.x, seam.outside.y, drop, ", ".join(outside) if not outside.is_empty() else "-"
	]


func _feature_line(feature: TerrainFeature, seam: SeamContext, won: FeatureSite) -> String:
	var failure := feature.first_failure(seam)
	if failure != null:
		return "  %s  fails: %s" % [feature.feature_name, failure.describe()]
	if won == null or won.feature != feature:
		return "  %s  qualifies (lost on order)" % feature.feature_name
	if won.facing != seam.inside:
		return "  %s  won from the other side" % feature.feature_name
	return "  %s  WON" % feature.feature_name


func _key(a: Vector2i, b: Vector2i) -> Vector4i:
	var first := a if a.x < b.x or (a.x == b.x and a.y < b.y) else b
	var second := b if first == a else a
	return Vector4i(first.x, first.y, second.x, second.y)


func _load_tables() -> void:
	if _effects == null:
		_effects = load(InfluenceEffectTable.BOARD_PATH)
	if _features == null:
		_features = load(TerrainFeatureTable.BOARD_PATH)


func _ensure_label() -> void:
	if _label != null:
		return
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_label.offset_left = -MARGIN - WIDTH
	_label.offset_top = MARGIN + HEIGHT + MARGIN
	_label.offset_right = -MARGIN
	_label.offset_bottom = MARGIN + HEIGHT + MARGIN + HEIGHT
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
