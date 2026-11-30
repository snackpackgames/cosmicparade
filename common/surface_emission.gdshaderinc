// The web of divine light in the gaps between a riser's stones.
//
// Its own file rather than a third line in `surface_maps.gdshaderinc`, because only one
// shader samples it: a lid's ground has no web, and its hex boundary is the whole of its
// light. An include every consumer does not fully read is an include that hands a material
// a parameter it never uses.
//
// Nearest, like albedo: this is a colour, laid tessera by tessera, and interpolating two
// authored colours invents a third that was never in the palette (`adr/0001`).
// https://github.com/snackpackgames/cosmicparade/issues/165
uniform sampler2D emission_texture : source_color, filter_nearest_mipmap;
