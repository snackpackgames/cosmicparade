class_name BoardMaterial
extends RefCounted
## The realm's materials. A deliberate placeholder for deferred art: the authored influence
## effects and the authored ceiling effect replace this. It only has to render.
##
## Two entry points, because the ground is a hex and nothing else is. `create_ground` grouts
## every hex's edges (https://github.com/snackpackgames/cosmicparade/issues/163); `create` is
## the plain surface every other mesh wears, including `FurnitureView`'s prisms -- those are
## inset by `FurnitureView.PRISM_INSET`, so the board's inradius would band the middle of a
## prism's face rather than its rim.
##
## The ground's grout numbers live here rather than as shader defaults: `hex_inradius` has to
## follow `HexCoordinates.CIRCUMRADIUS`, which its own doc calls the single source of truth
## for hex size, and Godot cannot read a shader default back without a rendering server, so a
## defaulted uniform could not be tested either.

const TEXTURE_SIZE := 8
const GROUT_WIDTH := 0.04
## Wider than the lids': a riser is seen edge-on from the realm's camera, so its band
## compresses with the wall where a lid's projects at close to full width.
const RISER_GROUT_WIDTH := 0.09
const GROUT_COLOR := Color(0.14, 0.12, 0.2)


## The plain surface, for every mesh that is not the board's ground.
static func create() -> ShaderMaterial:
	return _material("res://common/surface.gdshader")


## The board's ground, grouted along every hex edge.
static func create_ground() -> ShaderMaterial:
	var material := _material("res://realm/hex_surface.gdshader")
	material.set_shader_parameter(
		"hex_inradius", HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0
	)
	material.set_shader_parameter("hex_circumradius", HexCoordinates.CIRCUMRADIUS)
	material.set_shader_parameter("grout_width", GROUT_WIDTH)
	material.set_shader_parameter("riser_grout_width", RISER_GROUT_WIDTH)
	material.set_shader_parameter("grout_color", GROUT_COLOR)
	return material


static func _material(shader_path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(shader_path)
	material.set_shader_parameter("albedo_texture", ImageTexture.create_from_image(_tessera()))
	return material


## The placeholder tessera pattern: a two-tone checker, so the surface has something to show
## a texture filter and a UV scale against.
static func _tessera() -> Image:
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGB8)
	for y in TEXTURE_SIZE:
		for x in TEXTURE_SIZE:
			var shade := 0.62 if (x + y) % 2 == 0 else 0.55
			image.set_pixel(x, y, Color(shade, shade * 0.95, shade * 0.9))
	image.generate_mipmaps()
	return image
