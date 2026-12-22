class_name Structure
extends GameData
## One structure viewers can ask for: the shared vocabulary of demands and objectives, and the one
## checker for both (#353).
## https://github.com/snackpackgames/cosmicparade/issues/353

enum Kind { MELD, BURGEON, MELD_OF_THREE, BURGEON_STACK, CHAIN, CASCADE }

@export var kind: Kind = Kind.MELD
## Read only for CHAIN: how many tiles, connected hex to hex.
@export var size: int = 4


## Whether this event newly forms one, read while the board shows that moment.
func is_formed_by(event: PageantEvent, board: ParadeBoard) -> bool:
	match kind:
		Kind.MELD:
			return event.kind == PageantEvent.Kind.MELD_FORMED and _on_square(event)
		Kind.BURGEON:
			return event.kind == PageantEvent.Kind.BURGEON_FORMED and _on_square(event)
		Kind.MELD_OF_THREE:
			return event.kind == PageantEvent.Kind.MELD_OF_THREE_FORMED
		Kind.BURGEON_STACK:
			return event.kind == PageantEvent.Kind.BURGEON_FORMED and not _on_square(event)
		Kind.CHAIN:
			return event.kind == PageantEvent.Kind.PLACED and _completes_chain(event.hex, board)
		Kind.CASCADE:
			return event.kind == PageantEvent.Kind.FLIPPED and event.by_effect
	return false


## How many stand now. A cascade never stands.
func standing(board: ParadeBoard) -> int:
	if kind == Kind.CASCADE:
		return 0
	if kind == Kind.CHAIN:
		var long_groups := 0
		for group in _groups(board, {}):
			if group.size() >= size:
				long_groups += 1
		return long_groups
	var count := 0
	for shape in board.shapes:
		var overlaps := RuleCascade.overlaps(board, shape)
		var held := false
		match kind:
			Kind.MELD:
				held = not shape.is_triangle() and overlaps[0]
			Kind.BURGEON:
				held = not shape.is_triangle() and overlaps[2]
			Kind.MELD_OF_THREE:
				held = overlaps[1]
			Kind.BURGEON_STACK:
				held = shape.is_triangle() and overlaps[2]
		if held:
			count += 1
	return count


func describe() -> String:
	match kind:
		Kind.BURGEON:
			return "Burgeon"
		Kind.MELD_OF_THREE:
			return "Meld of three"
		Kind.BURGEON_STACK:
			return "Burgeon stack of three"
		Kind.CHAIN:
			return "Chain of %d" % size
		Kind.CASCADE:
			return "Cascade"
	return "Meld"


func _on_square(event: PageantEvent) -> bool:
	return event.shape != null and not event.shape.is_triangle()


## The tile at `hex` joins a group of at least `size`, and none of the groups it touches was one.
func _completes_chain(hex: Vector2i, board: ParadeBoard) -> bool:
	if board.tile_at(hex) == null:
		return false
	if _group_from(hex, board, {}).size() < size:
		return false
	for group in _groups(board, {hex: true}):
		if group.size() >= size and _touches(group, hex):
			return false
	return true


## The connected groups of tiles, leaving out the hexes in `skip`.
func _groups(board: ParadeBoard, skip: Dictionary) -> Array[Array]:
	var seen := skip.duplicate()
	var groups: Array[Array] = []
	for placed in board.tiles():
		if not seen.has(placed.hex):
			groups.append(_group_from(placed.hex, board, seen))
	return groups


## Every tile connected to `start` hex to hex, marking each in `seen`.
func _group_from(start: Vector2i, board: ParadeBoard, seen: Dictionary) -> Array[Vector2i]:
	var group: Array[Vector2i] = [start]
	seen[start] = true
	var index := 0
	while index < group.size():
		for neighbor in HexCoordinates.neighbors(group[index]):
			if not seen.has(neighbor) and board.tile_at(neighbor) != null:
				seen[neighbor] = true
				group.append(neighbor)
		index += 1
	return group


func _touches(group: Array, hex: Vector2i) -> bool:
	for member in group:
		if HexCoordinates.distance(member, hex) == 1:
			return true
	return false
