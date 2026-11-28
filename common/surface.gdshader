// Shared surface shader for every textured 3D mesh in the project.
//
// The sampler, and the reason its filter hint is pinned, live in
// `common/surface_sampler.gdshaderinc` -- `realm/hex_surface.gdshader` includes the same
// file, so the two cannot drift apart.
//
// Writes only ALBEDO: a spatial shader with no light() function still gets Godot's
// built-in lighting, shadows and ambient contribution, which terrain growing out of
// the board needs in order to read its height. Deliberately not unshaded.
shader_type spatial;

#include "res://common/surface_sampler.gdshaderinc"


void fragment() {
	ALBEDO = texture(albedo_texture, UV).rgb;
}
