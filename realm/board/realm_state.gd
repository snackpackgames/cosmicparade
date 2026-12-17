class_name RealmState
extends RefCounted
## The committed board: the realm's extent plus the pieces standing on it. The only thing stored
## twice is the occupancy index, which is a lookup table over `placements` and is rebuilt by
## every mutation. Zones are recomputed from the placements on every call and nothing caches
## them, the same ruling height got.
## https://github.com/snackpackgames/cosmicparade/issues/59

const STARTING_SHRINE_CAPACITY := 2

var geometry: RealmGeometry
var placements: Array[BoardPiece] = []

## How many shrines may stand on the board at once. The shrines the player owns are counted in the
## Storeroom, and a Swell that raises this grants that many there.
## https://github.com/snackpackgames/cosmicparade/issues/325
var shrine_capacity: int = STARTING_SHRINE_CAPACITY
## The piece that keeps the Mooring's pier clear: it stands on every pier hex, so occupancy keeps
## everything else off, the same one rule that keeps any two pieces apart (adr/0018). Null until
## the pier is moored.
## https://github.com/snackpackgames/cosmicparade/issues/243
var mooring_fixture: BoardPiece = null
## Zones a spirit's boon projects. They count as influence for `zones()` and so feed arrivals, but
## `shrine_zones()` never includes them, so they never reach the Altar's clay gate.
## https://github.com/snackpackgames/cosmicparade/issues/272
var boon_zones: Array[InfluenceZone] = []

# Which piece stands on a hex, keyed by hex. One index over furniture, shrines and the Altar
# alike: footprints never overlap is one rule, not three.
# https://github.com/snackpackgames/cosmicparade/issues/51
var _occupants: Dictionary[Vector2i, BoardPiece] = {}


func _init(realm_geometry: RealmGeometry) -> void:
	geometry = realm_geometry


## One zone per placement that projects one, derived afresh. Never stored. A piece that
## projects nothing is absent from the tally rather than a zero entry in it — #37's depth rule
## counts zones, so an empty entry would be miscounted as coverage.
## https://github.com/snackpackgames/cosmicparade/issues/37
## https://github.com/snackpackgames/cosmicparade/issues/75
func zones() -> Array[InfluenceZone]:
	var result: Array[InfluenceZone] = []
	for piece in placements:
		var zone := piece.zone()
		if zone != null:
			result.append(zone)
	result.append_array(boon_zones)
	return result


## The zones of shrines alone, fed ones only. `zones()` still returns everything, because
## fixtures raise ground like anything else; this is the narrower question the Altar asks.
## https://github.com/snackpackgames/cosmicparade/issues/30
## https://github.com/snackpackgames/cosmicparade/issues/79
func shrine_zones() -> Array[InfluenceZone]:
	var result: Array[InfluenceZone] = []
	for piece in vessel_placements():
		var zone := piece.zone()
		if zone != null:
			result.append(zone)
	return result


## The pieces that hold a vessel, fed or not: having the component is the capability.
## https://github.com/snackpackgames/cosmicparade/issues/135
func vessel_placements() -> Array[BoardPiece]:
	var result: Array[BoardPiece] = []
	for piece in placements:
		if piece.vessel() != null:
			result.append(piece)
	return result


## One parade passes over every offering. Returns the shrines whose offering lapsed.
## https://github.com/snackpackgames/cosmicparade/issues/272
func count_down_offerings() -> Array[BoardPiece]:
	var lapsed: Array[BoardPiece] = []
	for piece in vessel_placements():
		if piece.vessel().count_down():
			lapsed.append(piece)
	return lapsed


## Shrines standing on the board.
func shrines_standing() -> int:
	return vessel_placements().size()


## How many more shrines may stand before capacity is full. Derived, never stored.
## https://github.com/snackpackgames/cosmicparade/issues/325
func shrine_room() -> int:
	return shrine_capacity - shrines_standing()


## Stands the Altar on the origin in its default orientation, which exists at every core radius
## and after every wing, so no coordinate is authored. The state indexes the piece and does not
## parent it: the caller does that.
## https://github.com/snackpackgames/cosmicparade/issues/53
## https://github.com/snackpackgames/cosmicparade/issues/77
func place_altar(altar: PieceDefinition) -> BoardPiece:
	var piece := BoardPiece.create(altar, self)
	var carriable := piece.carriable()
	carriable.grab_offset = piece.grab_offset_at(Vector2i.ZERO)
	piece.set_pose(0, carriable.hexes_at(Vector2i.ZERO, 0))
	place(piece)
	return piece


## Moors the pier at the start site and stands its fixture on it. The state indexes the fixture
## and does not parent it: the caller does that, as with the Altar.
## https://github.com/snackpackgames/cosmicparade/issues/232
## https://github.com/snackpackgames/cosmicparade/issues/243
func place_mooring(shape: WingShape, fixture: PieceDefinition) -> BoardPiece:
	geometry.moor(shape, RealmGeometry.MOORING_START_STEPS, RealmGeometry.MOORING_START_ANCHOR)
	mooring_fixture = BoardPiece.create(fixture, self)
	follow_mooring()
	return mooring_fixture


## Re-poses the fixture on wherever the pier now is, the same node every time. While the pier is in
## hand it has no hexes, so the fixture stays off the board until it is set down.
func follow_mooring() -> void:
	if mooring_fixture == null:
		return
	if placements.has(mooring_fixture):
		remove(mooring_fixture)
	var pier := geometry.mooring_hexes()
	if pier.is_empty():
		return
	mooring_fixture.set_pose(geometry.mooring.steps, pier)
	place(mooring_fixture)


## True when the Altar's footprint has a hex on this wing and a hex off it. #53 relocates a wing
## with its contents and hands a straddling *furniture* footprint back to the player; the Altar
## has no destination to be returned to, so the lift is refused instead — a second named cause on
## the refusal a disconnecting lift already earns. An Altar wholly aboard travels with the wing,
## and one wholly off it never notices. The question lives here rather than on RealmGeometry
## because geometry knows nothing of placements and this asks about both.
## https://github.com/snackpackgames/cosmicparade/issues/53
## https://github.com/snackpackgames/cosmicparade/issues/77
func altar_straddles_wing(wing_index: int) -> bool:
	if wing_index < 0 or wing_index >= geometry.wings.size():
		return false
	var wing_hexes := _as_set(geometry.wings[wing_index].hexes())
	var aboard := false
	var ashore := false
	for hex in altar_hexes():
		if wing_hexes.has(hex):
			aboard = true
		else:
			ashore = true
	return aboard and ashore


## What the Altar reads from the shrines reaching it, derived afresh and never stored. Empty when
## no Altar stands.
## https://github.com/snackpackgames/cosmicparade/issues/79
func altar_reading() -> AltarReading:
	return AltarReading.of(altar_hexes(), shrine_zones())


## The Altar's footprint: the first piece that has an influence reader, or `[]` when none
## stands. Derived on every call, so it follows the Altar when it is relocated; a stored index
## went stale there once. Reports and does not assert: "every realm has one" holds by the absence
## of an Altar stock entry, not by a guard here.
## https://github.com/snackpackgames/cosmicparade/pull/102
## https://github.com/snackpackgames/cosmicparade/issues/128
func altar_hexes() -> Array[Vector2i]:
	for piece in placements:
		if piece.reader() != null:
			return piece.hexes
	return []


## The piece standing on this hex, or null. Answers for every hex of a footprint.
func occupant_at(hex: Vector2i) -> BoardPiece:
	return _occupants.get(hex)


func place(piece: BoardPiece) -> void:
	placements.append(piece)
	for hex in piece.hexes:
		_occupants[hex] = piece


func remove(piece: BoardPiece) -> void:
	placements.erase(piece)
	for hex in piece.hexes:
		if _occupants.get(hex) == piece:
			_occupants.erase(hex)


## The pieces that lie wholly inside the given hexes.
func placements_within(hexes: Array[Vector2i]) -> Array[BoardPiece]:
	var wanted := _as_set(hexes)
	var result: Array[BoardPiece] = []
	for piece in placements:
		var inside := true
		for hex in piece.hexes:
			inside = inside and wanted.has(hex)
		if inside:
			result.append(piece)
	return result


## The pieces that overlap the given hexes at all.
func placements_touching(hexes: Array[Vector2i]) -> Array[BoardPiece]:
	var wanted := _as_set(hexes)
	var result: Array[BoardPiece] = []
	for piece in placements:
		for hex in piece.hexes:
			if wanted.has(hex):
				result.append(piece)
				break
	return result


func _as_set(hexes: Array[Vector2i]) -> Dictionary:
	var hex_set: Dictionary = {}
	for hex in hexes:
		hex_set[hex] = true
	return hex_set
