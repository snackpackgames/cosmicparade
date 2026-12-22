class_name ParadeTestTiles
extends RefCounted
## Builders for parade tests: tiles with chosen domains and rules, where every part left out is
## inert in solo. A helper, not a test.


## Flips adjacent rival tiles: solo has no rival, so it never acts.
static func inert_effect() -> TileEffect:
	var effect := FlipAction.new()
	effect.where = place(TileWhere.Reach.ADJACENT)
	effect.whose = whose(TileWhose.Owner.RIVAL)
	return effect


## Flips when an adjacent rival tile is placed: solo has no rival, so it never fires.
static func inert_trigger() -> TileTrigger:
	var trigger := PlacedTrigger.new()
	trigger.where = place(TileWhere.Reach.ADJACENT)
	trigger.whose = whose(TileWhose.Owner.RIVAL)
	return trigger


static func place(reach: TileWhere.Reach, steps := 1) -> TileWhere:
	var where := TileWhere.new()
	where.reach = reach
	where.steps = steps
	return where


static func whose(
	owner := TileWhose.Owner.ANY, kinship := TileWhose.Kinship.ANY
) -> TileWhose:
	var result := TileWhose.new()
	result.owner = owner
	result.kinship = kinship
	return result


## `parts` may hold `front`, `front_trigger`, `back` and `back_trigger`, and `lustre` as a Lustre
## or as the TileEffect it grants. Anything missing is inert, and there is no lustre.
static func tile(domains: Array, parts := {}) -> Tile:
	var clay := Clay.new()
	clay.clay_name = "Test clay"
	clay.domains.assign(domains)
	clay.effect = parts.get("back", inert_effect())
	clay.trigger = parts.get("back_trigger", inert_trigger())
	var glaze := Glaze.new()
	glaze.glaze_name = "Test glaze"
	glaze.trigger = parts.get("front_trigger", inert_trigger())
	glaze.oxidation = GlazeVariant.new()
	glaze.oxidation.look_name = "Test look"
	glaze.oxidation.effect = parts.get("front", inert_effect())
	glaze.reduction = glaze.oxidation
	return Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION, _lustre(parts.get("lustre")))


static func _lustre(part: Variant) -> Lustre:
	if part == null or part is Lustre:
		return part
	var lustre := Lustre.new()
	lustre.lustre_name = "Test lustre"
	lustre.ability = part
	return lustre
