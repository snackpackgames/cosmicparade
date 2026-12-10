extends GutTest

var _roster: TileRoster
var _preview: FacePreview


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_preview = load("res://ui/workbench/face_preview.tscn").instantiate()
	add_child_autofree(_preview)


func _named(items: Array, property: String, wanted: String) -> Resource:
	for item: Resource in items:
		if item.get(property) == wanted:
			return item
	return null


func _moss_copper_pine() -> Tile:
	var clay: Clay = _named(_roster.clays, "clay_name", "Moss loam")
	var glaze: Glaze = _named(_roster.glazes, "glaze_name", "Copper")
	var fuel: Fuel = _named(_roster.fuels, "fuel_name", "Dry pine")
	return Tile.create(clay, glaze, fuel.atmosphere)


func test_preview_lines_come_from_describe() -> void:
	var tile := _moss_copper_pine()
	_preview.show_face(tile, true)
	assert_eq(_preview.lines(), PackedStringArray([
		"Copper Turquoise",
		"Counts as Forest",
		"Project this tile's domain influence onto adjacent tiles.",
		"Flips when a meld forms adjacent.",
	]))
	_preview.show_face(tile, false)
	assert_eq(_preview.lines(), PackedStringArray([
		"Moss loam",
		"Counts as Forest",
		"Root each adjacent own tile.",
		"Flips when a burgeon forms within 2 steps.",
	]))


func test_a_lustred_front_adds_its_lustre_line() -> void:
	var sap_glow: Lustre = _named(_warden_lustres().lustres, "lustre_name", "Sap glow")
	_preview.show_face(_moss_copper_pine().with_lustre(sap_glow), true)
	assert_eq(_preview.lines()[3], "✦ Sap glow: Root this tile.")
	assert_eq(_preview.lines().size(), 5)


# The Moss Warden's lustre list, the first in the placeholder spirit roster.
func _warden_lustres() -> LustreList:
	return (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0]
