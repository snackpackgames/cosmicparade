class_name Carry
extends Node
## The carry state machine: click to lift, the thing rides one targeted hex, click to place,
## cancel to go back. Validity is a property of the current target, re-evaluated on every aim and
## rotate, and placing a refused target is inert. It only ever talks to a `Carriable`, and it
## writes nothing itself: the carriable announces, and its owner writes.
## https://github.com/snackpackgames/cosmicparade/issues/54

signal lifted(carriable: Carriable)
signal aimed(hexes: Array[Vector2i], verdict: CarryVerdict)
signal placed(hexes: Array[Vector2i])
signal cancelled

var carriable: Carriable
var orientation := 0
var target := Vector2i.ZERO

var _verdict: CarryVerdict
# Carry state, never board state: where a thing from inventory arrives.
# https://github.com/snackpackgames/cosmicparade/issues/56
var _last_placed_orientation := 0


func is_carrying() -> bool:
	return carriable != null


func verdict() -> CarryVerdict:
	return _verdict


## `own_orientation` is the orientation the thing carries when lifted, or -1 when it has none of
## its own (it came from inventory, so the carry's sticky orientation applies).
func lift(thing: Carriable, at: Vector2i, own_orientation := -1) -> void:
	if is_carrying():
		return
	thing.lift()
	carriable = thing
	orientation = _last_placed_orientation if own_orientation < 0 else own_orientation
	target = at
	lifted.emit(thing)
	_evaluate()


func aim(hex: Vector2i) -> void:
	if not is_carrying():
		return
	target = hex
	_evaluate()


func rotate_once() -> void:
	if not is_carrying():
		return
	orientation = (orientation + 1) % carriable.orientation_count
	_evaluate()


## Inert while the target is refused: nothing is written and the player keeps carrying.
func place() -> bool:
	if not is_carrying() or not _verdict.allowed:
		return false
	var hexes := carriable.hexes_at(target, orientation)
	carriable.commit(target, orientation)
	_last_placed_orientation = orientation
	_clear()
	placed.emit(hexes)
	return true


func cancel() -> void:
	if not is_carrying():
		return
	carriable.restore()
	_clear()
	cancelled.emit()


func _evaluate() -> void:
	_verdict = carriable.verdict_at(target, orientation)
	var hexes := carriable.hexes_at(target, orientation)
	carriable.hold(hexes, _verdict)
	aimed.emit(hexes, _verdict)


func _clear() -> void:
	carriable = null
	_verdict = null
