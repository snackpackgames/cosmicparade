extends GutTest
## The recipe: a name and one spec per component, and the piece built from it has exactly those.


func _piece(domain: Domain.Kind, radius: int) -> Furniture:
	var piece := Furniture.new()
	piece.piece_name = "test piece"
	piece.carriable = CarriableSpec.new()
	var projection := InfluenceProjectionSpec.new()
	projection.domain = domain
	projection.reach = radius
	piece.projection = projection
	return piece


func _built(definition: PieceDefinition) -> BoardPiece:
	return autofree(BoardPiece.create(definition, RealmState.new(RealmGeometry.new())))


func test_a_bare_piece_definition_projects_nothing() -> void:
	# https://github.com/snackpackgames/cosmicparade/issues/77 — the Altar projects no
	# domain, no radius, and nothing for #37's tally. Null, not an empty zone.
	var piece := PieceDefinition.new()
	assert_null(piece.carriable)
	assert_null(piece.projection)
	assert_null(piece.vessel)
	assert_null(piece.reading)
	assert_null(_built(piece).zone_over([Vector2i.ZERO] as Array[Vector2i]))


func test_a_piece_reads_influence_when_it_carries_a_reading() -> void:
	var piece := PieceDefinition.new()
	piece.reading = InfluenceReadingSpec.new()
	assert_not_null(_built(piece).reader())


func test_furniture_projects_its_authored_domain_at_its_authored_radius() -> void:
	var piece := _built(_piece(Domain.Kind.FLAME, 2))
	var zone := piece.zone_over([Vector2i.ZERO] as Array[Vector2i])
	assert_eq(zone.domain, Domain.Kind.FLAME)
	assert_eq(zone.hex_count(), 19)


func test_furniture_is_a_piece_definition() -> void:
	assert_true(_piece(Domain.Kind.FOREST, 1) is PieceDefinition)
