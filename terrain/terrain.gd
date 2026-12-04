class_name Terrain
extends Node
## Grows terrain on the realm board. On every rebuild it re-derives biome ground and feature sites
## from the board's zones, sets each hex's cover, and diffs feature scenes by seam: an unchanged
## feature keeps its node, a changed one grows and fades. Nothing is cached; realm never reads this.
## https://github.com/snackpackgames/cosmicparade/issues/191
## https://github.com/snackpackgames/cosmicparade/issues/197

@export var board: RealmBoard

var _effects: InfluenceEffectTable
var _features: TerrainFeatureTable
var _bodies: Dictionary[Vector4i, FeatureBody] = {}
var _stood_on: Dictionary[Vector4i, FeatureSite] = {}


func _ready() -> void:
	_effects = load(InfluenceEffectTable.BOARD_PATH)
	_features = load(TerrainFeatureTable.BOARD_PATH)
	board.rebuilt.connect(_rederive)


## The feature standing on this seam, or null.
func feature_at(key: Vector4i) -> FeatureBody:
	var body: FeatureBody = _bodies.get(key)
	if body == null or not _is_live(body):
		return null
	return body


func feature_count() -> int:
	var count := 0
	for body in _bodies.values():
		if _is_live(body):
			count += 1
	return count


func _rederive() -> void:
	var hexes := board.hexes()
	var ground := TerrainDerivation.biome_ground(hexes, board.zones, _effects)
	for hex in hexes:
		board.hex_space(hex).set_cover(ground.get(hex))
	var wanted: Dictionary[Vector4i, FeatureSite] = {}
	for site in TerrainDerivation.sites(hexes, board.zones, _effects, _features):
		wanted[site.key] = site
	for key in _bodies.keys():
		var body := _bodies[key]
		if not _is_live(body):
			_forget(key)
		elif not wanted.has(key) or not _same_site(_stood_on[key], wanted[key]):
			body.vanish()
			_forget(key)
	for key in wanted:
		var site := wanted[key]
		if _bodies.has(key):
			_pose(_bodies[key], site)
			continue
		var space := board.hex_space(site.facing)
		if site.feature.scene == null or space == null:
			continue
		var body := site.feature.scene.instantiate() as FeatureBody
		space.attach(body)
		_pose(body, site)
		body.appear()
		_bodies[key] = body
		_stood_on[key] = site


func _is_live(body: FeatureBody) -> bool:
	return (is_instance_valid(body) and not body.is_queued_for_deletion()
			and not body.is_vanishing() and body.is_inside_tree())


func _forget(key: Vector4i) -> void:
	_bodies.erase(key)
	_stood_on.erase(key)


func _same_site(stood: FeatureSite, wanted: FeatureSite) -> bool:
	return stood.feature == wanted.feature and stood.facing == wanted.facing


# Local to the facing hex's space: the seam midpoint, turned to face out, and a fall as tall as
# the drop it spans.
func _pose(body: FeatureBody, site: FeatureSite) -> void:
	var offset := (HexCoordinates.center_of(site.toward) - HexCoordinates.center_of(site.facing))
	var outward := offset.normalized()
	body.position = Vector3(offset.x, 0.0, offset.z) * 0.5
	body.rotation.y = atan2(outward.x, outward.z)
	if not site.feature.spans_drop:
		body.scale.y = 1.0
	elif board.hex_space(site.toward) != null:
		body.scale.y = site.drop * Elevation.STEP_RATIO * HexCoordinates.CIRCUMRADIUS
	else:
		body.scale.y = board.hex_space(site.facing).top_height() - HexSpace.BASE_Y
