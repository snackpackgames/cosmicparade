class_name TerrainDerivation
extends RefCounted
## Biome ground and feature sites, derived from the zones on every call and stored nowhere.
## Regions are clipped to the board first; an off-board neighbour is the void. Occupancy is ignored.
## https://github.com/snackpackgames/cosmicparade/issues/182
## https://github.com/snackpackgames/cosmicparade/issues/185


## Each interior hex of every clipped region, mapped to its region's first effect.
static func biome_ground(
	board: Array[Vector2i], zones: Array[InfluenceZone], table: InfluenceEffectTable
) -> Dictionary:
	var ground: Dictionary = {}
	for region in Meld.regions_on(board, zones, table):
		for hex in region.interior():
			ground[hex] = region.effects[0] if not region.effects.is_empty() else null
	return ground


## One context per neighbour of `hex` outside `hex`'s clipped region, the void included. Empty
## when `hex` is uncovered or off the board.
static func seams_from(
	hex: Vector2i, board: Array[Vector2i], zones: Array[InfluenceZone], table: InfluenceEffectTable
) -> Array[SeamContext]:
	var result: Array[SeamContext] = []
	if not board.has(hex):
		return result
	for region in Meld.regions_on(board, zones, table):
		if region.contains(hex):
			return _seams(hex, region, board, zones)
	return result


static func sites(
	board: Array[Vector2i],
	zones: Array[InfluenceZone],
	table: InfluenceEffectTable,
	features: TerrainFeatureTable
) -> Array[FeatureSite]:
	var grouped: Dictionary = {}
	for region in Meld.regions_on(board, zones, table):
		for hex in region.boundary():
			for seam in _seams(hex, region, board, zones):
				var key := _key(seam.inside, seam.outside)
				if not grouped.has(key):
					grouped[key] = [] as Array[SeamContext]
				grouped[key].append(seam)

	var result: Array[FeatureSite] = []
	for key: Vector4i in grouped:
		var contexts: Array[SeamContext] = grouped[key]
		for feature in features.features:
			var qualifying: Array[SeamContext] = []
			for seam in contexts:
				if feature.qualifies(seam):
					qualifying.append(seam)
			if qualifying.is_empty():
				continue
			result.append(_site(key, feature, _facing_context(qualifying)))
			break
	return result


static func _seams(
	hex: Vector2i, region: MeldRegion, board: Array[Vector2i], zones: Array[InfluenceZone]
) -> Array[SeamContext]:
	var result: Array[SeamContext] = []
	var interior_size := region.interior().size()
	for neighbor in HexCoordinates.neighbors(hex):
		if region.contains(neighbor):
			continue
		var seam := SeamContext.new()
		seam.inside = hex
		seam.outside = neighbor
		seam.outside_on_board = board.has(neighbor)
		seam.inside_counts = Elevation.zone_counts(hex, zones)
		seam.inside_depth = Elevation.depth_at(hex, zones)
		if seam.outside_on_board:
			seam.outside_counts = Elevation.zone_counts(neighbor, zones)
			seam.outside_depth = Elevation.depth_at(neighbor, zones)
		seam.region_interior_size = interior_size
		result.append(seam)
	return result


static func _facing_context(qualifying: Array[SeamContext]) -> SeamContext:
	var best := qualifying[0]
	for seam in qualifying:
		if seam.inside_depth > best.inside_depth:
			best = seam
		elif seam.inside_depth == best.inside_depth and _before(seam.inside, best.inside):
			best = seam
	return best


static func _site(key: Vector4i, feature: TerrainFeature, seam: SeamContext) -> FeatureSite:
	var site := FeatureSite.new()
	site.key = key
	site.feature = feature
	site.facing = seam.inside
	site.toward = seam.outside
	site.drop = seam.inside_depth - seam.outside_depth
	return site


static func _key(a: Vector2i, b: Vector2i) -> Vector4i:
	var first := a if _before(a, b) else b
	var second := b if first == a else a
	return Vector4i(first.x, first.y, second.x, second.y)


static func _before(a: Vector2i, b: Vector2i) -> bool:
	return a.x < b.x or (a.x == b.x and a.y < b.y)
