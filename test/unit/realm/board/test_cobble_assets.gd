extends GutTest
## The committed cobble bake: the four maps the board's shader samples, and the graph they
## came from.
##
## These are the first real art assets in the repo, and the only thing keeping them in step
## with their source is the hash this pins -- Material Maker is a maintainer tool, not CI, so
## editing the graph changes nothing a player sees until someone re-runs the bake.
## https://github.com/snackpackgames/cosmicparade/issues/165

const PTEX := "res://assets/realm/cobble.ptex"
const MAPS := ["albedo", "normal", "emission", "orm"]
## The six stone colours and the mortar, as the graph's palette colorize pins them. These
## are the only colours the bake can hold, because the per-cell scalar is quantized before
## this palette is read off the far side of it -- quantizing the finished albedo instead
## snaps each channel on its own and invents hues no stone ever had.
const PALETTE := [
	Color(0.26, 0.25, 0.34),
	Color(0.34, 0.32, 0.42),
	Color(0.32, 0.36, 0.48),
	Color(0.44, 0.42, 0.52),
	Color(0.46, 0.40, 0.42),
	Color(0.58, 0.56, 0.64),
	Color(0.055, 0.045, 0.105),
]
## How many of `PALETTE`'s entries are stones. The last one is the mortar between them, which
## is the cobble's own business -- a lid is weathered ground and has no mortar. Split named
## here rather than counted there, so `test_ground_assets.gd` can read the stones it shares
## with this bake without holding a second copy of them.
const STONES := 6


func test_every_map_the_shader_samples_is_committed_at_tessera_scale() -> void:
	for map: String in MAPS:
		var texture: Texture2D = load("res://assets/realm/cobble_%s.png" % map)
		assert_not_null(texture, "%s is missing" % map)
		assert_eq(texture.get_width(), 256)
		assert_eq(texture.get_height(), 256)


func test_the_bake_still_matches_the_graph_it_came_from() -> void:
	# Both halves are checked for length first, because `FileAccess` answers a missing file
	# with an empty string on either side -- an absent graph and an absent hash would
	# otherwise agree with each other and this test would pass with nothing committed.
	var recorded := FileAccess.get_file_as_string(PTEX + ".sha256").strip_edges()
	assert_eq(recorded.length(), 64, "no hash beside the graph -- run scripts/bake-materials.sh")
	var actual := FileAccess.get_sha256(ProjectSettings.globalize_path(PTEX))
	assert_eq(actual.length(), 64, "no graph at %s" % PTEX)
	assert_eq(
		actual,
		recorded,
		"the graph moved and the textures did not -- re-run scripts/bake-materials.sh"
	)


func test_the_stones_are_the_palette_and_not_a_gradient() -> void:
	# Counting distinct colours cannot say this: the bake is box-downsampled from 2048 to
	# 256, so every stone boundary averages two tesserae and the texture holds about 1500
	# colours whatever the palette is. What separates a quantized palette from a ramp is
	# that almost every texel sits on one of seven authored colours -- a ramp would have no
	# single colour above a few percent -- and that none of the seven went missing, which
	# is how the spike caught a greyscale average starving its darkest and lightest stones.
	var image := (load("res://assets/realm/cobble_albedo.png") as Texture2D).get_image()
	var texels := image.get_width() * image.get_height()
	var share := PackedFloat32Array()
	share.resize(PALETTE.size())
	for y in image.get_height():
		for x in image.get_width():
			var index := _palette_index(image.get_pixel(x, y))
			if index >= 0:
				share[index] += 1.0 / texels
	var total := 0.0
	for index in PALETTE.size():
		total += share[index]
		assert_gt(
			share[index], 0.04, "palette colour %d is all but absent from the bake" % index
		)
	assert_gt(total, 0.75, "the texture is mostly not the palette -- a ramp, not tesserae")


## Which authored colour a texel is, or -1 for one of the averages the downsample makes at a
## stone's edge. The tolerance is a hair over one 8-bit step, which is all that separates
## these floats from what the exporter wrote.
func _palette_index(texel: Color) -> int:
	for index in PALETTE.size():
		var colour: Color = PALETTE[index]
		if (
			absf(texel.r - colour.r) <= 0.006
			and absf(texel.g - colour.g) <= 0.006
			and absf(texel.b - colour.b) <= 0.006
		):
			return index
	return -1
