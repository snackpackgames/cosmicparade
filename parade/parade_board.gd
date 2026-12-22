class_name ParadeBoard
extends RefCounted
## The parade ground's state: its tiles, lasting zones, blight and blessings. Domains are derived
## on every read, never stored (#346, #351, #360).
## https://github.com/snackpackgames/cosmicparade/issues/351

var hexes: Array[Vector2i] = []
var shapes: Array[ParadeShape] = []

var _present: Dictionary[Vector2i, bool] = {}
var _tiles: Dictionary[Vector2i, PlacedTile] = {}
## Each zone is `[center: Vector2i, steps: int, domain: int]`.
var _zones: Array[Array] = []
var _blighted: Dictionary[Vector2i, bool] = {}
var _blessed: Dictionary[Vector2i, bool] = {}


func _init(radius: int, starting_blight: Array[Vector2i]) -> void:
	hexes = ParadeLattice.hexes(radius)
	shapes = ParadeLattice.shapes(hexes)
	for hex in hexes:
		_present[hex] = true
	for hex in starting_blight:
		blight(hex)


func has_hex(hex: Vector2i) -> bool:
	return _present.has(hex)


func tile_at(hex: Vector2i) -> PlacedTile:
	return _tiles.get(hex)


func tiles() -> Array[PlacedTile]:
	var result: Array[PlacedTile] = []
	for hex in hexes:
		if _tiles.has(hex):
			result.append(_tiles[hex])
	return result


func put(placed: PlacedTile) -> void:
	_tiles[placed.hex] = placed


func remove(placed: PlacedTile) -> void:
	if _tiles.get(placed.hex) == placed:
		_tiles.erase(placed.hex)


## Ascending: the clay domains of the tile here, of every projection reaching here, and of every
## manifested zone covering here.
func domains_on(hex: Vector2i) -> Array[int]:
	var found: Dictionary[int, bool] = {}
	if not has_hex(hex):
		return []
	for placed in tiles():
		var reach: int = 0 if placed.hex == hex else placed.projection_steps
		if HexCoordinates.distance(placed.hex, hex) <= reach:
			for domain in placed.tile.domains():
				found[domain] = true
	for zone in _zones:
		if HexCoordinates.distance(zone[0], hex) <= zone[1]:
			found[zone[2]] = true
	var result: Array[int] = []
	result.assign(found.keys())
	result.sort()
	return result


## A lasting zone: it stays after the tile that made it has gone.
func add_zone(center: Vector2i, steps: int, domain: int) -> void:
	_zones.append([center, steps, domain])


func is_blighted(hex: Vector2i) -> bool:
	return _blighted.has(hex)


func blight(hex: Vector2i) -> void:
	if has_hex(hex):
		_blighted[hex] = true


## Clears the blight from every hex that carries a domain, and returns those hexes in hex order.
func cleanse_held() -> Array[Vector2i]:
	var cleansed: Array[Vector2i] = []
	for hex in hexes:
		if is_blighted(hex) and not domains_on(hex).is_empty():
			_blighted.erase(hex)
			cleansed.append(hex)
	return cleansed


## The share of hexes free of blight, 0 to 100.
func clean_percent() -> float:
	return 100.0 * (hexes.size() - _blighted.size()) / hexes.size()


## How many domains the shape's hexes carry between them; 0 when any of them carries none.
func distinct_domains(shape: ParadeShape) -> int:
	var found: Dictionary[int, bool] = {}
	for hex in shape.hexes:
		var domains := domains_on(hex)
		if domains.is_empty():
			return 0
		for domain in domains:
			found[domain] = true
	return found.size()


func is_meld(shape: ParadeShape) -> bool:
	return distinct_domains(shape) >= 2


## The domains every hex of the shape shares, ascending.
func burgeon_domains(shape: ParadeShape) -> Array[int]:
	var shared := domains_on(shape.hexes[0])
	for hex in shape.hexes.slice(1):
		var domains := domains_on(hex)
		shared = shared.filter(func(domain: int) -> bool: return domains.has(domain))
	return shared


func has_blessing(hex: Vector2i) -> bool:
	return _blessed.has(hex)


func leave_blessing(hex: Vector2i) -> void:
	if has_hex(hex):
		_blessed[hex] = true


## True, and the blessing is gone, when there was one here.
func use_blessing(hex: Vector2i) -> bool:
	return _blessed.erase(hex)


## Each domain present, against the fraction of all hexes carrying it, in ascending domain order.
func domain_shares() -> Dictionary[int, float]:
	var counts: Dictionary[int, int] = {}
	for hex in hexes:
		for domain in domains_on(hex):
			counts[domain] = counts.get(domain, 0) + 1
	var domains: Array[int] = []
	domains.assign(counts.keys())
	domains.sort()
	var shares: Dictionary[int, float] = {}
	for domain in domains:
		shares[domain] = float(counts[domain]) / hexes.size()
	return shares
