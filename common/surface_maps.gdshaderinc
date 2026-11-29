// The other three maps the cobble bake produces, for the shaders that light a surface
// rather than only colour it.
//
// Separate from `surface_sampler.gdshaderinc`, which every textured mesh includes: only the
// realm board samples these, and folding them in there would give every furniture material
// three parameters it never reads. Both files exist for the same reason -- Godot has no
// project-wide 3D texture filter, so a filter hint written twice is a hint that will
// eventually disagree with itself, and `test/unit/common/test_surface_shader.gd` fails if a
// consumer declares one of its own.
//
// Two different filters, deliberately. A tessera is a flat authored colour and interpolating
// two of them invents a third that was never in the palette (`adr/0001`), so emission stays
// nearest-filtered like albedo. A surface normal and a roughness are quantities rather than
// colours, and interpolating a quantity is simply correct -- nearest-filtered relief
// staircases instead.
// https://github.com/snackpackgames/cosmicparade/issues/165
uniform sampler2D normal_texture : filter_linear_mipmap;
uniform sampler2D orm_texture : filter_linear_mipmap;
uniform sampler2D emission_texture : source_color, filter_nearest_mipmap;
