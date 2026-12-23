extends GutTest
## One tile as the sidebar lists it: every rule line comes from the rule's own describe().

var _row: TileRow
var _tile: Tile


func before_each() -> void:
	_row = autofree(TileRow.new())
	add_child(_row)
	var lustre := FlipAction.new()
	lustre.where = ParadeTestTiles.place(TileWhere.Reach.ADJACENT)
	lustre.whose = ParadeTestTiles.whose()
	_tile = ParadeTestTiles.tile([Domain.Kind.FOREST, Domain.Kind.FLAME], {"lustre": lustre})
	_tile.lustre.spirit = SpiritDefinition.new()
	_tile.lustre.spirit.spirit_name = "Moss Warden"


func test_a_drawn_tile_reads_its_domains_and_front_then_its_back_in_grey() -> void:
	_row.show_tile(_tile)
	var lines := _row.lines()
	assert_eq(lines[0], "Forest and Flame")
	assert_eq(lines[1], _tile.front_effect().describe())
	assert_eq(lines[2], _tile.front_trigger().describe())
	assert_eq(lines[3], "✦ %s: %s" % [_tile.lustre.lustre_name, _tile.lustre.describe()])
	assert_eq(
		_row.grey_lines(),
		PackedStringArray([_tile.back_effect().describe(), _tile.back_trigger().describe()])
	)


func test_a_tile_without_lustre_has_no_lustre_line() -> void:
	var plain := ParadeTestTiles.tile([Domain.Kind.FOREST])
	_row.show_tile(plain)
	assert_eq(_row.lines().size(), 5)


func test_a_face_down_tile_reads_its_back_first() -> void:
	var placed := PlacedTile.create(_tile, Vector2i.ZERO)
	placed.front_up = false
	placed.flips = 1
	_row.show_placed(placed, 0)
	var lines := _row.lines()
	assert_eq(lines[1], _tile.back_effect().describe())
	assert_eq(lines[2], _tile.back_trigger().describe())
	assert_true(_row.grey_lines().has(_tile.front_effect().describe()))
	assert_true(lines.has("Flipped 1 of 2"))
	assert_false(lines.has("Blessed"))


func test_a_placed_tile_shows_its_shield_and_blessing() -> void:
	var placed := PlacedTile.create(_tile, Vector2i.ZERO)
	placed.boosted = true
	_row.show_placed(placed, 2)
	var lines := _row.lines()
	assert_eq(lines[1], _tile.front_effect().describe())
	assert_true(lines.has("Flipped 0 of 2"))
	assert_true(lines.has("Shield 2"))
	assert_true(lines.has("Blessed"))


func test_no_shield_line_without_charges() -> void:
	_row.show_placed(PlacedTile.create(_tile, Vector2i.ZERO), 0)
	for line in _row.lines():
		assert_false(line.begins_with("Shield"))


func test_showing_again_replaces_the_lines() -> void:
	_row.show_tile(_tile)
	_row.show_tile(ParadeTestTiles.tile([Domain.Kind.STONE]))
	assert_eq(_row.lines()[0], "Stone")
	assert_eq(_row.lines().size(), 5)
