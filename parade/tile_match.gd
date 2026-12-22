class_name TileMatch
extends RefCounted
## Which tiles a rule's place and owner pick out on the parade ground (#349, #360). Places are
## measured on hexes only, and a tile never matches itself except through *this tile*.
## https://github.com/snackpackgames/cosmicparade/issues/349

## Far enough to cover any ground.
const EVERYWHERE := 1000


## This tile 0, adjacent 1, within N is N, anywhere EVERYWHERE; a blessing adds one.
static func steps_of(where: TileWhere, boosted := false) -> int:
	var steps := 0
	match where.reach:
		TileWhere.Reach.ADJACENT:
			steps = 1
		TileWhere.Reach.WITHIN:
			steps = where.steps
		TileWhere.Reach.ANYWHERE:
			steps = EVERYWHERE
	return steps + (1 if boosted else 0)


static func is_match(
	subject: PlacedTile, other: PlacedTile, where: TileWhere, whose: TileWhose, boosted := false
) -> bool:
	if other == subject:
		return where.reach == TileWhere.Reach.THIS_TILE
	var distance := HexCoordinates.distance(subject.hex, other.hex)
	if distance < 1 or distance > steps_of(where, boosted):
		return false
	return _is_whose(subject, other, whose)


## In hex order.
static func matching(
	board: ParadeBoard, subject: PlacedTile, where: TileWhere, whose: TileWhose, boosted := false
) -> Array[PlacedTile]:
	var result: Array[PlacedTile] = []
	for other in board.tiles():
		if is_match(subject, other, where, whose, boosted):
			result.append(other)
	return result


## Solo: own and any match every tile, rival none. Kinship compares clay domains only.
static func _is_whose(subject: PlacedTile, other: PlacedTile, whose: TileWhose) -> bool:
	if whose.owner == TileWhose.Owner.RIVAL:
		return false
	if whose.kinship == TileWhose.Kinship.ANY:
		return true
	var shares := false
	var others := other.tile.domains()
	for domain in subject.tile.domains():
		shares = shares or others.has(domain)
	return shares == (whose.kinship == TileWhose.Kinship.SHARES)
