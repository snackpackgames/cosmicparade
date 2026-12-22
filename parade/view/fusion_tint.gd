class_name FusionTint
extends RefCounted
## The one colour a lit shape wears on the parade ground: an authored effect's, never a blend
## (adr/0004).


## The colour of the entry with the most domains among those `domains` can claim, ties to the
## earlier entry; transparent when none claims.
static func of(domains: Array[int], table: InfluenceEffectTable) -> Color:
	var available: Dictionary = {}
	for domain in domains:
		available[domain] = true
	var best: InfluenceEffectEntry = null
	for entry in table.entries:
		if entry.claims_within(available) and (
			best == null or entry.domains.size() > best.domains.size()
		):
			best = entry
	return best.effect.color if best != null else Color.TRANSPARENT
