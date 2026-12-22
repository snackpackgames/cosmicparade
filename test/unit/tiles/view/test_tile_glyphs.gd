extends GutTest

const NAMES: Array[StringName] = [
	&"flip",
	&"project",
	&"root",
	&"bless",
	&"manifest",
	&"placed",
	&"flips",
	&"meld",
	&"burgeon",
	&"present",
	&"blight",
]


func test_every_vocabulary_entry_has_its_own_glyph() -> void:
	var unknown := TileGlyphs.texture(&"unknown").get_image().get_data()
	for glyph_name in NAMES:
		var image := TileGlyphs.texture(glyph_name).get_image()
		assert_eq(image.get_size(), Vector2i(8, 8), str(glyph_name))
		assert_ne(image.get_data(), unknown, str(glyph_name))


func test_an_unknown_glyph_falls_back() -> void:
	assert_eq(
		TileGlyphs.texture(&"no_such").get_image().get_data(),
		TileGlyphs.texture(&"unknown").get_image().get_data()
	)


func test_textures_are_cached() -> void:
	assert_same(TileGlyphs.texture(&"flip"), TileGlyphs.texture(&"flip"))
