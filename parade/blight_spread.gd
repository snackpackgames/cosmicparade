class_name BlightSpread
extends RefCounted
## Where the blight goes next (#351): hexes with no blight and no domain that touch blight, the most
## surrounded first, then in hex order. A domain on a hex wards it.
## https://github.com/snackpackgames/cosmicparade/issues/351


## Up to `count` hexes, fewer when fewer can be taken. Changes nothing on the board.
static func next(board: ParadeBoard, count: int) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	var pressure: Dictionary[Vector2i, int] = {}
	for hex in board.hexes:
		if board.is_blighted(hex) or not board.domains_on(hex).is_empty():
			continue
		var blighted := 0
		for neighbor in HexCoordinates.neighbors(hex):
			if board.is_blighted(neighbor):
				blighted += 1
		if blighted > 0:
			candidates.append(hex)
			pressure[hex] = blighted
	# sort_custom is not stable, so ties fall back to hex order explicitly.
	candidates.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool:
			if pressure[a] != pressure[b]:
				return pressure[a] > pressure[b]
			return a.x < b.x or (a.x == b.x and a.y < b.y)
	)
	return candidates.slice(0, count)
