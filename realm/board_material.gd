class_name BoardMaterial
extends RefCounted
## The realm's materials.
##
## Two entry points, because the ground is a hex and nothing else is. `create_ground` wears the
## baked cobble and grouts every hex's edges
## (https://github.com/snackpackgames/cosmicparade/issues/163,
## https://github.com/snackpackgames/cosmicparade/issues/165); `create` is the plain surface
## every other mesh wears, including `FurnitureView`'s prisms -- those are inset by
## `FurnitureView.PRISM_INSET`, so the board's inradius would band the middle of a prism's face
## rather than its rim, and they keep the two-tone checker that is still deferred art.
##
## The ground's four maps are baked from `assets/realm/cobble.ptex` by
## `scripts/bake-materials.sh` and committed. They are `load`ed rather than generated, so the
## look is art the user can open in Material Maker and change without reading GLSL -- which is
## the whole reason for baking at all.
##
## The ground's grout numbers live here rather than as shader defaults: `hex_inradius` has to
## follow `HexCoordinates.CIRCUMRADIUS`, which its own doc calls the single source of truth
## for hex size, and Godot cannot read a shader default back without a rendering server, so a
## defaulted uniform could not be tested either.

## From a hex's centre to the middle of an edge. Derived from `HexCoordinates.CIRCUMRADIUS`,
## which its own doc calls the single source of truth for hex size, so nothing here holds a
## second copy of it.
const INRADIUS := HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0
## Where the bake writes, named once: `_ground_map` reads each of the four off this.
const COBBLE := "res://assets/realm/cobble_%s.png"
const TEXTURE_SIZE := 8
const GROUT_WIDTH := 0.04
## Wider than the lids': a riser is seen edge-on from the realm's camera, so its band
## compresses with the wall where a lid's projects at close to full width.
const RISER_GROUT_WIDTH := 0.09
## The divine power, and how it is balanced. Every number here was settled by rendering the
## board at its own camera: pulling the seam further up gives tube lighting, pulling it down
## loses the hex read. They are constants with uniforms rather than shader literals so the
## look is dialled without touching GLSL.
const SEAM_COLOR := Color(0.35, 0.85, 1.0)
const DIVINE_ENERGY := 1.0
const SEAM_ENERGY := 2.2
const SEAM_FLOOR := 0.055
const SEAM_DARKENING := 0.22
## How far in from an exposed edge the board's rim breaks into loose stones, in world units.
##
## Derived, not chosen. `FurnitureView.PRISM_INSET` leaves this much of every lid with no
## furniture geometry on it, ever, so a break bounded by it cannot remove ground a placed
## piece stands on -- and it happens to be a little under one stone deep, which is the depth
## at which stones straddling the boundary drop whole and the edge reads as ragged stone
## rather than as a cut. Clamping it to `GROUT_WIDTH` instead, as an earlier draft did, is
## wrong by about eight times: no whole stone fits in a band that narrow.
##
## Written out rather than read off `FurnitureView`, because the board does not depend on
## what stands on it (`adr/0018`). `test_board_material.gd` pins the relationship.
## The fraction of a lid, measured in from an edge, that no furniture prism can ever reach:
## `1 - FurnitureView.PRISM_INSET`. Written out rather than read off `FurnitureView`, because
## the board does not depend on what stands on it (`adr/0018`).
const FURNITURE_FREE_MARGIN := 0.3
const RIM_BREAK_WIDTH := FURNITURE_FREE_MARGIN * INRADIUS
## How hard the baked normal map bends the surface. 1.0 is the map at the strength the graph
## baked it; the relief it gives is most of what makes the board read as a pile of stones
## rather than as a picture of one.
const RELIEF := 1.0


## The plain surface, for every mesh that is not the board's ground.
static func create() -> ShaderMaterial:
	return _material("res://common/surface.gdshader")


## The board's ground: the baked cobble, grouted along every hex edge.
static func create_ground() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://realm/hex_surface.gdshader")
	material.set_shader_parameter("albedo_texture", _ground_map("albedo"))
	material.set_shader_parameter("normal_texture", _ground_map("normal"))
	material.set_shader_parameter("orm_texture", _ground_map("orm"))
	material.set_shader_parameter("emission_texture", _ground_map("emission"))
	# The mesh applies this to each vertex's world position (`HexSpace._add_vertex`); the
	# shader needs the same number to project a riser's UV down its own wall, and a second
	# copy of it here is a second copy that can drift.
	material.set_shader_parameter("uv_scale", HexSpace.UV_SCALE)
	material.set_shader_parameter("relief", RELIEF)
	material.set_shader_parameter("hex_inradius", INRADIUS)
	material.set_shader_parameter("hex_circumradius", HexCoordinates.CIRCUMRADIUS)
	material.set_shader_parameter("grout_width", GROUT_WIDTH)
	material.set_shader_parameter("riser_grout_width", RISER_GROUT_WIDTH)
	material.set_shader_parameter("seam_color", SEAM_COLOR)
	material.set_shader_parameter("divine_energy", DIVINE_ENERGY)
	material.set_shader_parameter("seam_energy", SEAM_ENERGY)
	material.set_shader_parameter("seam_floor", SEAM_FLOOR)
	material.set_shader_parameter("seam_darkening", SEAM_DARKENING)
	material.set_shader_parameter("rim_break_width", RIM_BREAK_WIDTH)
	return material


## One baked map. Kept as its own function so the four `load` calls are one line of source
## and gdlint's `duplicated-load` has nothing to object to.
static func _ground_map(map: String) -> Texture2D:
	return load(COBBLE % map)


static func _material(shader_path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(shader_path)
	material.set_shader_parameter("albedo_texture", ImageTexture.create_from_image(_tessera()))
	return material


## The placeholder tessera pattern for everything that is not the board's ground: a two-tone
## checker, so the surface has something to show a texture filter and a UV scale against.
static func _tessera() -> Image:
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGB8)
	for y in TEXTURE_SIZE:
		for x in TEXTURE_SIZE:
			var shade := 0.62 if (x + y) % 2 == 0 else 0.55
			image.set_pixel(x, y, Color(shade, shade * 0.95, shade * 0.9))
	image.generate_mipmaps()
	return image
