extends GutTest

var _roster: TileRoster
var _view: TileView


func before_each() -> void:
	_roster = load(TileRoster.PLACEHOLDER_PATH)
	_view = load("res://tiles/view/tile_view.tscn").instantiate()
	add_child_autofree(_view)


func _clay(clay_name: String) -> Clay:
	for clay in _roster.clays:
		if clay.clay_name == clay_name:
			return clay
	return null


func _glaze(glaze_name: String) -> Glaze:
	for glaze in _roster.glazes:
		if glaze.glaze_name == glaze_name:
			return glaze
	return null


func _lustre(lustre_name: String) -> Lustre:
	for lustre in (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0].lustres:
		if lustre.lustre_name == lustre_name:
			return lustre
	return null


func test_the_top_carries_the_glaze_colour_and_the_domain_rim() -> void:
	var tile := Tile.create(_clay("Moss loam"), _glaze("Copper"), Atmosphere.Kind.OXIDATION)
	_view.show_tile(tile)
	var top := _view.material_for(TileView.TOP)
	assert_eq(top.get_shader_parameter("glaze_colour"), tile.variant().colour)
	assert_eq(top.get_shader_parameter("domain_a"), TileColours.domain(Domain.Kind.FOREST))
	assert_false(top.get_shader_parameter("two_domain"))


func test_a_two_domain_clay_splits_the_rim() -> void:
	var clay := _clay("Ashwood clay")
	var tile := Tile.create(clay, _glaze("Copper"), Atmosphere.Kind.OXIDATION)
	_view.show_tile(tile)
	var top := _view.material_for(TileView.TOP)
	assert_true(top.get_shader_parameter("two_domain"))
	assert_eq(top.get_shader_parameter("domain_b"), TileColours.domain(Domain.Kind.FLAME))
	var bottom := _view.material_for(TileView.BOTTOM)
	assert_eq(bottom.get_shader_parameter("clay_colour_b"), clay.marble_colour)


func test_an_unmarbled_clay_has_no_second_clay_colour() -> void:
	var clay := _clay("Moss loam")
	_view.show_tile(Tile.create(clay, _glaze("Copper"), Atmosphere.Kind.OXIDATION))
	var bottom := _view.material_for(TileView.BOTTOM)
	assert_eq(bottom.get_shader_parameter("clay_colour_b"), clay.body_colour)


func test_face_down_reads_the_clay_rules() -> void:
	var tile := Tile.create(
		_clay("Moss loam"), _glaze("Copper"), Atmosphere.Kind.OXIDATION, _lustre("Sap glow")
	)
	_view.show_tile(tile)
	var bottom := _view.material_for(TileView.BOTTOM)
	assert_same(
		bottom.get_shader_parameter("glyph_effect"),
		TileGlyphs.texture(tile.back_effect().glyph_name())
	)
	assert_false(bottom.get_shader_parameter("lustred"))
	assert_true(_view.material_for(TileView.TOP).get_shader_parameter("lustred"))


func test_showing_a_plain_tile_after_a_lustred_one_clears_the_lustre() -> void:
	var clay := _clay("Moss loam")
	var glaze := _glaze("Copper")
	_view.show_tile(Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION, _lustre("Sap glow")))
	_view.show_tile(Tile.create(clay, glaze, Atmosphere.Kind.OXIDATION))
	assert_false(_view.material_for(TileView.TOP).get_shader_parameter("lustred"))


func test_set_face_up_false_turns_the_tile_over() -> void:
	_view.set_face_up(false)
	assert_false(_view.is_face_up())
	assert_true(_view.basis.y.is_equal_approx(Vector3.DOWN))
	_view.set_face_up(true)
	assert_true(_view.is_face_up())
