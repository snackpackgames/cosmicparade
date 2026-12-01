extends GutTest
## The authored shrine: one hex, no criteria, one radius for all.


func _authored() -> Shrine:
	return load("res://data/realm/shrine/plain_shrine.tres")


func test_a_shrine_is_one_hex_with_no_criteria() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/74 — single-hex because every
	# multi-hex footprint at radius 2 projects 24-29 of 37 hexes; criteria-free because
	# the README says shrines are freely placed.
	var shrine := _authored()
	assert_eq(shrine.carriable.shape, Footprint.Shape.SINGLE)
	assert_eq(shrine.carriable.criteria.size(), 0)
	assert_eq(shrine.projection.reach, 2)


func test_a_shrine_projects_what_its_vessel_holds() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/75
	var shrine := _authored()
	assert_true(shrine.projection.from_vessel)
	assert_not_null(shrine.vessel, "it holds an offering")
	assert_null(shrine.reading)


func test_a_shrine_is_a_piece_definition() -> void:
	# One piece supertype over furniture, shrines and the Altar alike.
	# https://github.com/snackpackgames/cosmicparade/issues/74
	assert_true(_authored() is PieceDefinition)
