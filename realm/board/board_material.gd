class_name BoardMaterial
extends RefCounted
## The realm's materials.
##
## Three entry points. The board's ground is two of them, because its two faces are two
## different things: `create_lid` wears the weathered ground baked from
## `assets/realm/ground.ptex`, and `create_riser` wears the cobble from
## `assets/realm/cobble.ptex` -- the same rock, cut open. `HexSpace` puts them on two separate
## nodes, so a biome can later replace what grows on a hex without touching the stone it sits
## on. https://github.com/snackpackgames/cosmicparade/issues/165
##
## `create` is the plain surface every other mesh wears, including each piece's `PrismStack` --
## those are inset by `PrismStack.PRISM_INSET`, so the board's inradius would band the
## middle of a prism's face rather than its rim, and they keep the two-tone checker that is
## still deferred art.
##
## Both bakes are written by `scripts/bake-materials.sh` and committed. They are `load`ed
## rather than generated, so the look is art the user can open in Material Maker and change
## without reading GLSL -- which is the whole reason for baking at all.
##
## The numbers live here rather than as shader defaults: `hex_inradius` has to follow
## `HexCoordinates.CIRCUMRADIUS`, which its own doc calls the single source of truth for hex
## size, and Godot cannot read a shader default back without a rendering server, so a
## defaulted uniform could not be tested either.

## From a hex's centre to the middle of an edge. Derived from `HexCoordinates.CIRCUMRADIUS`,
## which its own doc calls the single source of truth for hex size, so nothing here holds a
## second copy of it.
const INRADIUS := HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0
## The lid's own baked mesh, read to find where its rim actually is.
const LID_MESH := "res://assets/realm/hex_lid.res"
## Where each bake writes, named once: `_baked_map` reads every map off one of these.
const COBBLE := "res://assets/realm/cobble_%s.png"
const GROUND := "res://assets/realm/ground_%s.png"
const PLANKS := "res://assets/realm/planks_%s.png"
const TEXTURE_SIZE := 8
const GROUT_WIDTH := 0.04
## Wider than the lids': a riser is seen edge-on from the realm's camera, so its band
## compresses with the wall where a lid's projects at close to full width. Both reach the
## shader through the same `grout_width` uniform, since each face carries one band.
const RISER_GROUT_WIDTH := 0.09
## How many tiles of the baked texture span one world unit. The mesh carries no UV scale at all
## any more -- both shaders build their UVs from world position -- so these are the one place the
## board's texture density is set.
##
## A riser's tile spans two world units at 128 pixels per world unit. A lid's spans four, so the
## outcroppings do not stamp once per hex.
const RISER_UV_SCALE := 0.5
const LID_UV_SCALE := RISER_UV_SCALE * 0.5
## The divine power, and how it is balanced. Every number here was settled by rendering the
## board at its own camera: pulling the seam further up gives tube lighting, pulling it down
## loses the hex read. They are constants with uniforms rather than shader literals so the
## look is dialled without touching GLSL.
const SEAM_COLOR := Color(0.35, 0.85, 1.0)
const DIVINE_ENERGY := 1.0
const SEAM_ENERGY := 2.2
const SEAM_FLOOR := 0.055
## A lid has no web behind its boundary, so its floor is the whole of its light and is far
## larger than a riser's -- which is small because it is added on top of something already
## bright. What keeps the lid's from reading as neon piping is the rock breaking it: where a
## boundary crosses an outcropping it is occluded, so the light comes up between the chunks.
const LID_SEAM_FLOOR := 0.3
const SEAM_ROCK_OCCLUSION := 0.85
const SEAM_DARKENING := 0.22
## How hard the baked normal map bends the surface. 1.0 is the map at the strength the graph
## baked it; the relief it gives is most of what makes the board read as a pile of stones
## rather than as a picture of one.
const RELIEF := 1.0
## The influence reading layers, as the bits `influence_layers` carries in both board shaders: a
## glaze on the lid's tiles, the effect's colour in the riser's web, and coloured hex seams. Each
## is toggled on its own. https://github.com/snackpackgames/cosmicparade/issues/186
const LAYER_GLAZE := 1
const LAYER_WALLS := 2
const LAYER_SEAMS := 4
const LAYERS_ALL := LAYER_GLAZE | LAYER_WALLS | LAYER_SEAMS


## The plain surface, for every mesh that is not the board's ground.
static func create() -> ShaderMaterial:
	return _material("res://common/surface.gdshader")


## A hex's top face: the weathered ground, with the hex boundary banded across it.
static func create_lid() -> ShaderMaterial:
	var material := _board_material("res://realm/board/lid_surface.gdshader", GROUND, LID_UV_SCALE)
	material.set_shader_parameter("grout_width", GROUT_WIDTH)
	material.set_shader_parameter("hex_inradius", lid_inradius())
	material.set_shader_parameter("seam_floor", LID_SEAM_FLOOR)
	material.set_shader_parameter("seam_rock_occlusion", SEAM_ROCK_OCCLUSION)
	return material


## The Mooring pier's deck: the plank bake on its own shader, banded and glazed like a lid, with
## its boards turned per hex to run along the pier (`PierSpace.configure_deck`).
## https://github.com/snackpackgames/cosmicparade/issues/285
static func create_pier_deck() -> ShaderMaterial:
	var material := _board_material("res://realm/board/pier_deck.gdshader", PLANKS, LID_UV_SCALE)
	material.set_shader_parameter("grout_width", GROUT_WIDTH)
	material.set_shader_parameter("hex_inradius", lid_inradius())
	material.set_shader_parameter("seam_floor", LID_SEAM_FLOOR)
	return material


## The cut wood: a deck's edge and the posts under it. The planks laid triplanar, so a wall or a
## post shows wood whichever way it faces, without a shader of its own. Projected in world space at
## the deck's own scale: in mesh space the riser's 0.15 scale would crush a whole tile into the
## deck's edge, and a post's boards would be four times the deck's.
static func create_pier_edge() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = _baked_map(PLANKS, "albedo")
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * LID_UV_SCALE
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	material.roughness = 0.9
	return material


## Where the lid's rim actually is, measured from the baked mesh rather than assumed.
##
## A flat-topped hex's lid reaches `INRADIUS`, but a bevelled one does not: the bevel belongs to
## the riser, so the lid's flat cap is inset by however deep the chamfer was authored. Banding
## against `INRADIUS` would then put the seam outside the lid entirely and it would never draw.
##
## Read from the art rather than copied from it. The bevel is authored once, in
## `assets/realm/hex_prism_source.tscn`; re-bevel it, re-bake, and the band follows on its own.
## https://github.com/snackpackgames/cosmicparade/issues/165
static func lid_inradius() -> float:
	var lid := load(LID_MESH) as ArrayMesh
	return lid.get_aabb().size.x * 0.5 * sqrt(3.0) / 2.0


## The ground cover an interior hex wears over its lid. One material for the whole board, like the
## lid's: each hex's two colours ride along as instance uniforms.
## https://github.com/snackpackgames/cosmicparade/issues/182
static func create_cover() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://realm/board/ground_cover.gdshader")
	material.set_shader_parameter("grout_width", GROUT_WIDTH)
	material.set_shader_parameter("hex_inradius", lid_inradius())
	material.set_shader_parameter("seam_color", SEAM_COLOR)
	material.set_shader_parameter("seam_floor", LID_SEAM_FLOOR)
	material.set_shader_parameter("seam_darkening", SEAM_DARKENING)
	return material


## A hex's walls: the cobble, its web of divine light, and the corner and lip bands.
static func create_riser() -> ShaderMaterial:
	var material := _board_material(
		"res://realm/board/riser_surface.gdshader", COBBLE, RISER_UV_SCALE
	)
	material.set_shader_parameter("emission_texture", _baked_map(COBBLE, "emission"))
	material.set_shader_parameter("grout_width", RISER_GROUT_WIDTH)
	material.set_shader_parameter("hex_circumradius", HexCoordinates.CIRCUMRADIUS)
	material.set_shader_parameter("seam_floor", SEAM_FLOOR)
	material.set_shader_parameter("divine_energy", DIVINE_ENERGY)
	material.set_shader_parameter("seam_energy", SEAM_ENERGY)
	return material


## What a lid and a riser share: three maps and the four numbers in
## `realm/board/hex_seam.gdshaderinc`. Each face then adds what only it has.
static func _board_material(shader: String, bake: String, uv_scale: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(shader)
	material.set_shader_parameter("albedo_texture", _baked_map(bake, "albedo"))
	material.set_shader_parameter("normal_texture", _baked_map(bake, "normal"))
	material.set_shader_parameter("orm_texture", _baked_map(bake, "orm"))
	# Each shader builds its own UV from world position, so the scale has to reach it as a
	# uniform. The mesh used to apply one too and this had to be derived from that; the geometry
	# is authored now and carries no UVs, so these constants are the only copy.
	material.set_shader_parameter("uv_scale", uv_scale)
	material.set_shader_parameter("relief", RELIEF)
	material.set_shader_parameter("seam_color", SEAM_COLOR)
	material.set_shader_parameter("seam_darkening", SEAM_DARKENING)
	return material


## One baked map. Kept as its own function so the seven `load` calls across the two bakes are
## one line of source and gdlint's `duplicated-load` has nothing to object to.
static func _baked_map(bake: String, map: String) -> Texture2D:
	return load(bake % map)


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
