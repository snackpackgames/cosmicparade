extends GutTest
## The committed plank bake the Mooring pier's deck samples, and the graph it came from.
## https://github.com/snackpackgames/cosmicparade/issues/285

const PTEX := "res://assets/realm/planks.ptex"
const MAPS := ["albedo", "normal", "orm"]
const TILE := 512
## Boards across the texture's U axis; they run along V.
const BOARDS := 8


func test_every_map_the_deck_samples_is_committed_at_its_own_scale() -> void:
	for map: String in MAPS:
		var texture: Texture2D = load("res://assets/realm/planks_%s.png" % map)
		assert_not_null(texture, "%s is missing" % map)
		if texture == null:
			continue
		assert_eq(texture.get_width(), TILE, map)
		assert_eq(texture.get_height(), TILE, map)


func test_the_bake_still_matches_the_graph_it_came_from() -> void:
	# Both halves are checked for length first: `FileAccess` answers a missing file with an empty
	# string on either side, and two empty strings would agree.
	var recorded := FileAccess.get_file_as_string(PTEX + ".sha256").strip_edges()
	assert_eq(recorded.length(), 64, "no hash beside the graph -- run scripts/bake-materials.sh")
	var actual := FileAccess.get_sha256(ProjectSettings.globalize_path(PTEX))
	assert_eq(actual.length(), 64, "no graph at %s" % PTEX)
	assert_eq(actual, recorded, "the graph moved and the textures did not -- re-bake")


func test_the_deck_carries_no_emission_map() -> void:
	assert_false(ResourceLoader.exists("res://assets/realm/planks_emission.png"))


# The ORM map's blue channel is the gap mask: 1 between boards. Across a row (U) it crosses every
# board's two edges; down a column (V) it crosses only the staggered end joints.
func test_the_boards_run_along_v() -> void:
	var texture: Texture2D = load("res://assets/realm/planks_orm.png")
	assert_not_null(texture, "no ORM map")
	if texture == null:
		return
	var orm := texture.get_image()
	assert_gte(_changes(orm, true, TILE / 3), BOARDS, "a row crosses every board")
	assert_lte(_changes(orm, false, TILE / 3 + 7), 6, "a column crosses only end joints")


func _changes(image: Image, along_row: bool, at: int) -> int:
	var changes := 0
	var was := false
	for i in image.get_width():
		var texel := image.get_pixel(i, at) if along_row else image.get_pixel(at, i)
		var gap := texel.b > 0.5
		if i > 0 and gap != was:
			changes += 1
		was = gap
	return changes
