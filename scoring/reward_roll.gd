class_name RewardRoll
extends RefCounted
## Rolls a pageant's dice on a tier's face table. A pure function of its RNG.


static func roll(
	dice: int,
	tier: RewardTier,
	roster: TileRoster,
	modifiers: Array[RewardModifier],
	rng: RandomNumberGenerator
) -> Array[RewardDie]:
	var result: Array[RewardDie] = []
	if tier == null or tier.faces.is_empty():
		return result
	var face_weights: Array[float] = []
	for face in tier.faces:
		face_weights.append(face.weight)
	for _i in dice:
		var face := tier.faces[_pick(face_weights, rng)]
		var items := _items_for(face.kind, roster)
		if items.is_empty():
			result.append(RewardDie.new(face))
			continue
		var item_weights: Array[float] = []
		for item in items:
			var weight := 1.0
			for modifier in modifiers:
				weight *= modifier.item_factor(item)
			item_weights.append(weight)
		result.append(RewardDie.new(face, items[_pick(item_weights, rng)]))
	return result


static func adherents_in(dice: Array[RewardDie]) -> int:
	var total := 0
	for die in dice:
		if die.face.kind == RewardFace.Kind.ADHERENTS:
			total += die.face.amount
	return total


static func materials_in(dice: Array[RewardDie]) -> Dictionary[GameData, int]:
	var totals: Dictionary[GameData, int] = {}
	for die in dice:
		if die.item != null:
			totals[die.item] = totals.get(die.item, 0) + die.face.amount
	return totals


static func _items_for(kind: RewardFace.Kind, roster: TileRoster) -> Array[GameData]:
	var items: Array[GameData] = []
	match kind:
		RewardFace.Kind.CLAY:
			items.assign(roster.clays)
		RewardFace.Kind.GLAZE:
			items.assign(roster.glazes)
		RewardFace.Kind.FUEL:
			items.assign(roster.fuels)
	return items


## An index chosen by cumulative weight, or evenly when the weights sum to nothing.
static func _pick(weights: Array[float], rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for weight in weights:
		total += weight
	if total <= 0.0:
		return rng.randi_range(0, weights.size() - 1)
	var target := rng.randf() * total
	var running := 0.0
	for index in weights.size():
		running += weights[index]
		if target < running:
			return index
	return weights.size() - 1
