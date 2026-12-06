class_name ManifestAction
extends TileEffect
## Lustre-only: the lustre's entity manifests on the board.


func glyph_name() -> StringName:
	return &"manifest"


func lustre_only() -> bool:
	return true


func _sentence(entity_name: String) -> String:
	if entity_name.is_empty():
		return "Manifest the entity's presence."
	return "Manifest the %s's presence." % entity_name
