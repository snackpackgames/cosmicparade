extends GutTest
## The footprint glyph draws one small hex per hex of a piece's footprint.
## https://github.com/snackpackgames/cosmicparade/issues/334


func test_a_bench_draws_three_hexes() -> void:
	var glyph: FootprintGlyph = add_child_autofree(FootprintGlyph.new())
	glyph.show_piece(load("res://data/realm/furniture/fern_bench.tres"))
	assert_eq(glyph.hex_count(), 3)


func test_a_piece_with_no_carriable_draws_one() -> void:
	var glyph: FootprintGlyph = add_child_autofree(FootprintGlyph.new())
	glyph.show_piece(PieceDefinition.new())
	assert_eq(glyph.hex_count(), 1)
