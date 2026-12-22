extends GutTest

var _roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)


func _named_clay(clay_name: String) -> Clay:
	for clay in _roster.clays:
		if clay.clay_name == clay_name:
			return clay
	return null


func _named_glaze(glaze_name: String) -> Glaze:
	for glaze in _roster.glazes:
		if glaze.glaze_name == glaze_name:
			return glaze
	return null


func test_the_line() -> void:
	var materials: Dictionary[GameData, int] = {
		_named_clay("Moss loam"): 3,
		_named_glaze("Cobalt"): 1,
	}
	assert_eq(RewardText.line(26, materials), "+26 adherents, 3 Moss loam, 1 Cobalt")


func test_the_line_leaves_out_zero_adherents() -> void:
	var materials: Dictionary[GameData, int] = {_named_glaze("Cobalt"): 1}
	assert_eq(RewardText.line(0, materials), "1 Cobalt")
