class_name AttractionCondition
extends GameData
## What draws a spirit to a shrine: one of these fruits on it, and the domain minimums met on
## the shrine's hex.

@export var fruits: Array[Fruit] = []
## Minimum zone count per domain, keyed by a `Domain.Kind` value.
@export var minimums: Dictionary[int, int] = {}


func accepts(fruit: Fruit) -> bool:
	return fruit in fruits


## `counts` is what `Elevation.zone_counts` returns.
func meets(counts: Dictionary) -> bool:
	for kind in minimums:
		if int(counts.get(kind, 0)) < minimums[kind]:
			return false
	return true


func describe() -> String:
	var fruit_names: Array[String] = []
	for fruit in fruits:
		fruit_names.append(fruit.fruit_name)
	var needs: Array[String] = []
	var kinds: Array = minimums.keys()
	kinds.sort()
	for kind in kinds:
		needs.append("%s ≥ %d" % [Domain.Kind.keys()[kind].capitalize(), minimums[kind]])
	return "%s · %s" % [" or ".join(fruit_names), " and ".join(needs)]
