// The two maps that light a surface rather than colour it, for both faces of the realm
// board: the baked normal and the baked ORM.
//
// Separate from `surface_sampler.gdshaderinc`, which every textured mesh includes: only the
// board samples these, and folding them in there would give every furniture material two
// parameters it never reads. Separate from `surface_emission.gdshaderinc` for the mirror
// reason: a lid has no web of light behind it, so only a riser samples one.
//
// All of these files exist for the same reason -- Godot has no project-wide 3D texture
// filter, so a filter hint written twice is a hint that will eventually disagree with
// itself, and `test/unit/common/test_surface_shader.gd` fails if a consumer declares one of
// its own.
//
// Linear, deliberately. A tessera is a flat authored colour and interpolating two of them
// invents a third that was never in the palette (`adr/0001`), which is why albedo and
// emission are nearest-filtered. A surface normal, a roughness, an occlusion and the lid's
// rock mask are quantities rather than colours, and interpolating a quantity is simply
// correct -- nearest-filtered relief staircases instead.
// https://github.com/snackpackgames/cosmicparade/issues/165
uniform sampler2D normal_texture : filter_linear_mipmap;
uniform sampler2D orm_texture : filter_linear_mipmap;
