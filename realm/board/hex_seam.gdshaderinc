// What a lid and a riser both have to know: how the texture is laid, how hard it bends the
// surface, and how wide and how bright the band along a hex boundary is.
//
// In one file for the reason `common/surface_maps.gdshaderinc` exists: a uniform declared in
// two shaders is a uniform that will eventually disagree with itself. Each face binds its own
// values -- a riser's band is wider because it is seen edge-on and compresses with the wall,
// and a lid's floor is far brighter because it is the only light that face has.
//
// Every one of these is set from a `BoardMaterial` constant and none is defaulted here. A
// shader default would be a second copy of a number `HexCoordinates.CIRCUMRADIUS` owns, and
// Godot cannot read a shader default back without a rendering server, so a defaulted uniform
// is neither single-sourced nor testable.
// https://github.com/snackpackgames/cosmicparade/issues/163
// https://github.com/snackpackgames/cosmicparade/issues/165

// How many texture tiles one world unit spans. A lid's tile covers four world units and a
// riser's two, so the two faces are told different numbers through the same name.
uniform float uv_scale;
// How hard the baked normal map bends the surface. Relief is most of what makes the board
// read as ground rather than as a picture of it.
uniform float relief;
// How far in from the boundary the band reaches, in world units. The seam between two
// neighbours is twice this, since each hex draws its own half; the board's outer rim is
// therefore half as wide as an interior seam, which is accepted -- telling rim from interior
// would need per-hex data the board does not otherwise carry.
uniform float grout_width : hint_range(0.0, 0.3);
// The divine power along a hex boundary, and how far it is floored.
uniform vec3 seam_color : source_color;
uniform float seam_floor;
// How far the surface under a boundary is taken down, so the light in the gap is what the
// eye catches rather than the ground beside it.
uniform float seam_darkening;
