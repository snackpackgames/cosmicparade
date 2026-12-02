class_name Carriable
extends Node
## The carry capability as a component: a shape, a pivot, and the rules that judge a target. It
## only answers and announces; its owner reacts to the signals. Every answer works on a node
## that is not in the tree and not at the pose asked about.
## https://github.com/snackpackgames/cosmicparade/issues/54

signal detached
signal held(hexes: Array[Vector2i], verdict: CarryVerdict)
signal committed(hexes: Array[Vector2i], orientation: int, origin: Vector2i)
signal restored

var offsets: Array[Vector2i] = []
var orientation_count := 1
## The grabbed hex, in the shape's unrotated frame: it stays under the target at every rotation.
var grab_offset := Vector2i.ZERO
var rules: Array[CarryRule] = []


func configure(
	shape_offsets: Array[Vector2i], orientations: int, carry_rules: Array[CarryRule]
) -> void:
	offsets = shape_offsets
	orientation_count = orientations
	rules = carry_rules


func hexes_at(target: Vector2i, orientation: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for offset in offsets:
		result.append(target + HexCoordinates.rotate(offset - grab_offset, orientation))
	return result


## Where offset (0, 0) lands.
func origin_at(target: Vector2i, orientation: int) -> Vector2i:
	return target + HexCoordinates.rotate(-grab_offset, orientation)


func verdict_at(target: Vector2i, orientation: int) -> CarryVerdict:
	var hexes := hexes_at(target, orientation)
	var origin := origin_at(target, orientation)
	for rule in rules:
		var verdict := rule.judge(hexes, orientation, origin)
		if not verdict.allowed:
			return verdict
	return CarryVerdict.new(true)


func describe_requirements() -> Array[CarryRequirement]:
	var result: Array[CarryRequirement] = []
	for rule in rules:
		result.append_array(rule.requirements())
	return result


func lift() -> void:
	detached.emit()


func hold(hexes: Array[Vector2i], verdict: CarryVerdict) -> void:
	held.emit(hexes, verdict)


func commit(target: Vector2i, orientation: int) -> void:
	committed.emit(hexes_at(target, orientation), orientation, origin_at(target, orientation))


func restore() -> void:
	restored.emit()
