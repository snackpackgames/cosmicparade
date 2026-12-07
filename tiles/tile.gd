class_name Tile
extends RefCounted
## A fired tile: a value of its slots. Never mutated after `create` (adr/0022).

var clay: Clay
var glaze: Glaze
var atmosphere: Atmosphere.Kind
var lustre: Lustre


static func create(
	new_clay: Clay, new_glaze: Glaze, new_atmosphere: Atmosphere.Kind, new_lustre: Lustre = null
) -> Tile:
	var tile := Tile.new()
	tile.clay = new_clay
	tile.glaze = new_glaze
	tile.atmosphere = new_atmosphere
	tile.lustre = new_lustre
	return tile


func key() -> String:
	return _key(_slot_id(lustre) if lustre != null else "")


func base_key() -> String:
	return _key("")


func variant() -> GlazeVariant:
	return glaze.variant(atmosphere)


func domains() -> Array[Domain.Kind]:
	return clay.domains.duplicate()


func front_effect() -> TileEffect:
	return variant().effect


func front_trigger() -> TileTrigger:
	return glaze.trigger


func back_effect() -> TileEffect:
	return clay.effect


func back_trigger() -> TileTrigger:
	return clay.trigger


func with_lustre(new_lustre: Lustre) -> Tile:
	if lustre != null:
		return null
	return Tile.create(clay, glaze, atmosphere, new_lustre)


func display_name() -> String:
	var text := "%s · %s %s" % [clay.clay_name, glaze.glaze_name, variant().look_name]
	if lustre != null:
		text += " · ✦ " + lustre.lustre_name
	return text


func _key(lustre_id: String) -> String:
	return "%s|%s|%d|%s" % [_slot_id(clay), _slot_id(glaze), atmosphere, lustre_id]


func _slot_id(slot: Resource) -> String:
	if slot.resource_path.is_empty():
		return "id:%d" % slot.get_instance_id()
	return slot.resource_path
