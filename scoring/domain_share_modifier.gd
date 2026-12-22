class_name DomainShareModifier
extends RewardModifier
## Weights a clay by how much of the final ground its domains cover.

var _shares: Dictionary[int, float]


func _init(shares: Dictionary[int, float]) -> void:
	_shares = shares


func item_factor(item: GameData) -> float:
	if not item is Clay:
		return 1.0
	var total := 0.0
	for kind in (item as Clay).domains:
		total += _shares.get(kind, 0.0)
	return total
