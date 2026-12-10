extends GutTest

var _thumbnail: TileThumbnail
var _plain: Tile
var _lustred: Tile


func before_each() -> void:
	var roster: TileRoster = load(TileRoster.PLACEHOLDER_PATH)
	_plain = Tile.create(roster.clays[0], roster.glazes[0], Atmosphere.Kind.OXIDATION)
	_lustred = _plain.with_lustre(_warden_lustres().lustres[0])
	_thumbnail = load("res://ui/tile_thumbnail/tile_thumbnail.tscn").instantiate()
	add_child_autofree(_thumbnail)


func _mode() -> int:
	return _thumbnail.get_node("SubViewport").render_target_update_mode


func test_the_viewport_matches_the_edge() -> void:
	_thumbnail.edge = 240
	assert_eq(_thumbnail.get_node("SubViewport").size, Vector2i(240, 240))
	assert_eq(_thumbnail.custom_minimum_size, Vector2(240, 240))


func test_only_a_lustred_front_keeps_rendering() -> void:
	_thumbnail.show_tile(_plain)
	assert_eq(_mode(), SubViewport.UPDATE_ONCE)
	_thumbnail.show_tile(_lustred)
	assert_eq(_mode(), SubViewport.UPDATE_ALWAYS)
	_thumbnail.show_tile(_lustred, false)
	assert_eq(_mode(), SubViewport.UPDATE_ONCE)


func test_the_back_shows_face_down() -> void:
	_thumbnail.show_tile(_plain, false)
	assert_false(_thumbnail.view().is_face_up())


func test_the_container_ignores_the_mouse() -> void:
	assert_eq(_thumbnail.mouse_filter, Control.MOUSE_FILTER_IGNORE)


# The Moss Warden's lustre list, the first in the placeholder spirit roster.
func _warden_lustres() -> LustreList:
	return (load(SpiritRoster.PLACEHOLDER_PATH) as SpiritRoster).lustre_lists[0]
