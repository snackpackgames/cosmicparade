class_name RealmRing
extends RefCounted
## The realm's action ring: which verb each action runs, what a piece's ring offers and refuses, and
## handing the chosen verb the piece the ring was opened on. Part of the realm's scene layer like
## `SpiritScreens`: `Realm` owns it, registers its verbs, and forwards its public calls here so the
## realm script stays one screen of wiring.

const RING_LABELS := {
	&"summon": "Summon", &"fire": "Fire", &"lustre": "Lustre", &"carry": "Carry",
	&"parade": "Parade", &"bags": "Bags", &"move": "Move",
}
const NOT_AVAILABLE_YET := "Not available yet"
## What a shrine's ring reads when its vessel holds nothing, and why Pull out is refused.
## https://github.com/snackpackgames/cosmicparade/issues/275
const EMPTY_VESSEL := "Empty"

var _ring: ActionRing
# The ring's verbs by action: label, handler and an optional refusal callable. A verb a piece
# offers with no entry here, or with an invalid handler, shows disabled.
var _actions: Dictionary = {}
# The piece whose ring is open, so a chosen verb is handed the piece it was chosen on.
var _piece: BoardPiece


func _init(ring: ActionRing) -> void:
	_ring = ring
	_ring.chosen.connect(_on_chosen)
	_ring.closed.connect(_on_closed)


## Registers what choosing `action` does. `handler` takes the piece; `refusal`, when valid, takes
## the piece too and returns "" or a reason, and is evaluated each time the ring opens.
func register(
	action: StringName, label: String, handler: Callable, refusal: Callable = Callable()
) -> void:
	_actions[action] = {"label": label, "handler": handler, "refusal": refusal}


func is_open() -> bool:
	return _ring.is_open()


## Opens `piece`'s ring at `at`, on screen. False, opening nothing, for a piece with no actions.
func open_for(piece: BoardPiece, at: Vector2) -> bool:
	if piece.actions().is_empty():
		return false
	_piece = piece
	_ring.open(at, entries_for(piece), caption_for(piece))
	return true


## One entry per verb `piece` offers, each with its refusal as of now.
func entries_for(piece: BoardPiece) -> Array[ActionRingEntry]:
	var entries: Array[ActionRingEntry] = []
	for action in piece.actions():
		var registered: Dictionary = _actions.get(action, {})
		var label: String = registered.get("label", RING_LABELS.get(action, str(action)))
		var refusal := ""
		var refusal_callable: Callable = registered.get("refusal", Callable())
		if refusal_callable.is_valid():
			refusal = refusal_callable.call(piece)
		if refusal == "" and not registered.get("handler", Callable()).is_valid():
			refusal = NOT_AVAILABLE_YET
		entries.append(ActionRingEntry.make(action, label, refusal))
	return entries


## What the piece holds, read through its vessel and never its type. No vessel, no caption.
static func caption_for(piece: BoardPiece) -> String:
	var vessel := piece.vessel()
	if vessel == null:
		return ""
	if not vessel.holds_offering():
		return EMPTY_VESSEL
	var unit := "parade" if vessel.parades_left == 1 else "parades"
	return "%s · %d %s left" % [vessel.offering.fruit_name, vessel.parades_left, unit]


func _on_chosen(action: StringName) -> void:
	var piece := _piece
	_piece = null
	var handler: Callable = _actions.get(action, {}).get("handler", Callable())
	if piece != null and handler.is_valid():
		handler.call(piece)


func _on_closed() -> void:
	_piece = null
