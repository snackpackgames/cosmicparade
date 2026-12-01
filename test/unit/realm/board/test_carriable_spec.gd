extends GutTest
## The authored carriable defaults.


func test_the_defaults_are_a_single_hex_turning_six_ways() -> void:
	var spec := CarriableSpec.new()
	assert_eq(spec.shape, Footprint.Shape.SINGLE)
	assert_eq(spec.anchor, Vector2i.ZERO)
	assert_eq(spec.criteria.size(), 0)
	assert_eq(spec.orientation_count, 6)


func test_every_authored_piece_recipe_has_a_carriable_spec() -> void:
	for folder in ["furniture", "shrine", "altar"]:
		var directory := "res://data/realm/%s" % folder
		for file_name in DirAccess.get_files_at(directory):
			if not file_name.ends_with(".tres"):
				continue
			var definition: PieceDefinition = load("%s/%s" % [directory, file_name])
			assert_not_null(definition.carriable, "%s/%s" % [folder, file_name])
