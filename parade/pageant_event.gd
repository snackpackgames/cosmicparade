class_name PageantEvent
extends RefCounted
## One thing that happened in a pageant, in the order it happened. The scene replays them.

enum Kind {
	ROUND_STARTED,
	BLIGHTED,
	DRAWN,
	PLACED,
	FLIPPED,
	SHIELDED,
	CLEANSED,
	MANIFESTED,
	MELD_FORMED,
	MELD_OF_THREE_FORMED,
	BURGEON_FORMED,
	PAID,
	OBJECTIVE_MET,
	RETURNED,
	BLESSED,
	ENDED,
}

var kind: Kind
var hex: Vector2i
var placed: PlacedTile
var tile: Tile
var front_up := true
var by_effect := false
var shape: ParadeShape
var text := ""
var amount := 0


static func of(new_kind: Kind, new_hex := Vector2i.ZERO) -> PageantEvent:
	var event := PageantEvent.new()
	event.kind = new_kind
	event.hex = new_hex
	return event
