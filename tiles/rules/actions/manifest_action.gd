class_name ManifestAction
extends TileEffect
## Lustre-only: the lustre's spirit manifests on the board.


func glyph_name() -> StringName:
	return &"manifest"


func lustre_only() -> bool:
	return true


func _sentence(spirit_name: String) -> String:
	if spirit_name.is_empty():
		return "Manifest the spirit's presence."
	return "Manifest the %s's presence." % spirit_name
