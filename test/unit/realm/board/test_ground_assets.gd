extends GutTest
## The committed ground bake: the three maps a lid samples, and the graph they came from.
##
## Material Maker is a maintainer tool and not CI, so editing the graph changes nothing a
## player sees until someone re-runs the bake. The hash below is what says so.
##
## The rest of this file pins what the design settled rather than what the graph happens to
## produce: a fifth of the surface is rock, the mask is a mask, moss never grows on soil, and
## the stone is the same stone the risers wear. None of it can be read off the render.
## https://github.com/snackpackgames/cosmicparade/issues/165

const PTEX := "res://assets/realm/ground.ptex"
const MAPS := ["albedo", "normal", "orm"]
## One tile spans four world units where the cobble's spans two, at the same 128 pixels per
## world unit. Large features at the cobble's tile size stamp once per hex.
const TILE := 512
## The six stone colours, read from the cobble's own test rather than copied into this one.
## The lid's rock and the riser's rock are the same stone and the top edge of every wall is
## the one place both bakes are visible at once, so a second copy of the list is a copy that
## goes stale the first time the cobble is re-palettized -- loudly there, silently here.
const COBBLE_TEST := preload("res://test/unit/realm/board/test_cobble_assets.gd")
## Sandy loam, dry and damp. Which ramp a tessera draws from follows a slow field, so the
## soil drifts rather than blotching.
const LOAM := [
	Color(0.56, 0.47, 0.35),
	Color(0.62, 0.53, 0.40),
	Color(0.52, 0.44, 0.33),
	Color(0.66, 0.58, 0.45),
	Color(0.38, 0.31, 0.24),
	Color(0.44, 0.36, 0.27),
	Color(0.33, 0.27, 0.21),
	Color(0.48, 0.40, 0.30),
]
const MOSS := Color(0.23, 0.40, 0.23)
## A hair over one 8-bit step, which is all that separates these floats from what the
## exporter wrote.
const TOLERANCE := 0.006

var _albedo: Image
var _orm: Image


func before_all() -> void:
	_albedo = (load("res://assets/realm/ground_albedo.png") as Texture2D).get_image()
	_orm = (load("res://assets/realm/ground_orm.png") as Texture2D).get_image()


func test_every_map_the_lid_samples_is_committed_at_its_own_scale() -> void:
	for map: String in MAPS:
		var texture: Texture2D = load("res://assets/realm/ground_%s.png" % map)
		assert_not_null(texture, "%s is missing" % map)
		assert_eq(texture.get_width(), TILE, map)
		assert_eq(texture.get_height(), TILE, map)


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


## A lid's only light is its own hex boundary, so there is no web behind it to bake.
func test_the_lid_carries_no_emission_map() -> void:
	assert_false(
		ResourceLoader.exists("res://assets/realm/ground_emission.png"),
		"a lid has no web: its boundary is the whole of its light"
	)


## Lid rock and riser rock are cut from the same stone. They are two graphs at two tile
## sizes, so nothing but this keeps their palettes together.
func test_the_lid_and_the_riser_are_cut_from_the_same_stone() -> void:
	var stone := _stone()
	var shares := _shares(stone)
	for index in stone.size():
		assert_gt(
			shares[index],
			0.005,
			"stone colour %d is absent from the lid, so the lip would not match" % index
		)


## Flat authored colours per tessera, not a ramp: blending two of them invents a third that
## was never in the palette (`adr/0001`).
func test_the_ground_is_its_palette_and_not_a_gradient() -> void:
	var palette: Array = _stone() + LOAM + [MOSS]
	var shares := _shares(palette)
	var total := 0.0
	for share: float in shares:
		total += share
	assert_gt(total, 0.70, "the texture is mostly not the palette -- a ramp, not tesserae")
	for index in LOAM.size():
		assert_gt(
			shares[COBBLE_TEST.STONES + index],
			0.02,
			"loam colour %d is all but absent, so the soil is one flat tan" % index
		)


## About a fifth. Flat sand with a few rocks on it reads as a desert and a busy pavement
## costs the hex read; the proportion between them is what the prototype settled.
func test_most_of_the_surface_is_soil() -> void:
	var rock := _mask_share()
	assert_gt(rock, 0.15, "a desert with a few rocks on it")
	assert_lt(rock, 0.40, "a pavement, which is what the risers are for")


## The mask rides in a linear-filtered map, so it softens at a chunk's edge and averages away
## with distance -- that is accepted, and it is what breaks the hex line organically. A ramp
## is not: the seam would dim everywhere instead of breaking.
func test_the_rock_mask_is_a_mask_and_not_a_gradient() -> void:
	var decided := 0.0
	var texels := _albedo.get_width() * _albedo.get_height()
	for y in _orm.get_height():
		for x in _orm.get_width():
			var mask := _orm.get_pixel(x, y).b
			if mask < 0.15 or mask > 0.85:
				decided += 1.0 / texels
	assert_gt(decided, 0.90, "the mask is a ramp, not a mask")


## Moss takes the high points of the rock. Neither loam nor a single shed stone has height to
## be high on, so neither ever wears it.
func test_moss_never_grows_on_the_soil() -> void:
	var moss := 0
	for y in _albedo.get_height():
		for x in _albedo.get_width():
			if not _near(_albedo.get_pixel(x, y), MOSS):
				continue
			moss += 1
			assert_gt(
				_orm.get_pixel(x, y).b, 0.5, "moss at %d,%d is growing on soil" % [x, y]
			)
	assert_gt(moss, 0, "there is no moss at all")


## Roughness is baked rather than set from GDScript, which is how the cobble already works.
## Rock is the smoothest thing up here; moss is the roughest.
func test_rock_is_the_smoothest_thing_up_there() -> void:
	var rock_total := 0.0
	var rock_count := 0
	var soil_total := 0.0
	var soil_count := 0
	for y in _orm.get_height():
		for x in _orm.get_width():
			var texel := _orm.get_pixel(x, y)
			if texel.b > 0.85:
				rock_total += texel.g
				rock_count += 1
			elif texel.b < 0.15:
				soil_total += texel.g
				soil_count += 1
	assert_gt(rock_count, 0, "no rock to measure")
	assert_gt(soil_count, 0, "no soil to measure")
	assert_lt(
		rock_total / rock_count,
		soil_total / soil_count,
		"rock reads rougher than soil, so the two surfaces catch the light the same way"
	)


## The stones both bakes share: the cobble's palette without the mortar at the end of it.
func _stone() -> Array:
	return (COBBLE_TEST.PALETTE as Array).slice(0, COBBLE_TEST.STONES)


## What share of the texture each of `palette`'s colours holds. Counting distinct colours
## cannot answer this: the bake is box-downsampled from 2048, so every tessera boundary
## averages two colours and the texture holds thousands whatever the palette is.
func _shares(palette: Array) -> PackedFloat32Array:
	var shares := PackedFloat32Array()
	shares.resize(palette.size())
	var texels := _albedo.get_width() * _albedo.get_height()
	for y in _albedo.get_height():
		for x in _albedo.get_width():
			var texel := _albedo.get_pixel(x, y)
			for index in palette.size():
				if _near(texel, palette[index]):
					shares[index] += 1.0 / texels
					break
	return shares


func _mask_share() -> float:
	var rock := 0.0
	var texels := _orm.get_width() * _orm.get_height()
	for y in _orm.get_height():
		for x in _orm.get_width():
			if _orm.get_pixel(x, y).b > 0.5:
				rock += 1.0 / texels
	return rock


func _near(texel: Color, colour: Color) -> bool:
	return (
		absf(texel.r - colour.r) <= TOLERANCE
		and absf(texel.g - colour.g) <= TOLERANCE
		and absf(texel.b - colour.b) <= TOLERANCE
	)
