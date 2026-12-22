class_name PlacementPreview
extends RefCounted
## What placing a tile on a hex would fuse and cleanse, for the carry preview (#352, #360): its
## clay domains and its front projection, a blessing included. Flips and lustre abilities are not
## previewed. The board is left exactly as it was.
## https://github.com/snackpackgames/cosmicparade/issues/352

## The shapes that would gain a meld, a meld of three or a burgeon, in board order.
var shapes: Array[ParadeShape] = []
## The blighted hexes that would be cleansed, in hex order.
var cleansed: Array[Vector2i] = []


## Empty for a hex off the board or already taken.
static func of(board: ParadeBoard, tile: Tile, hex: Vector2i) -> PlacementPreview:
	if not board.has_hex(hex) or board.tile_at(hex) != null:
		return PlacementPreview.new()
	var before: Dictionary[ParadeShape, Array] = {}
	for shape in board.shapes:
		before[shape] = RuleCascade.overlaps(board, shape)
	var placed := PlacedTile.create(tile, hex)
	placed.boosted = board.has_blessing(hex)
	var front := tile.front_effect()
	if front is ProjectAction:
		placed.projection_steps = RuleCascade.projection_of(board, placed, front)
	board.put(placed)
	var preview := PlacementPreview.new()
	for shape in board.shapes:
		var now := RuleCascade.overlaps(board, shape)
		for i in now.size():
			if now[i] and not before[shape][i]:
				preview.shapes.append(shape)
				break
	for blighted in board.hexes:
		if board.is_blighted(blighted) and not board.domains_on(blighted).is_empty():
			preview.cleansed.append(blighted)
	board.remove(placed)
	return preview
