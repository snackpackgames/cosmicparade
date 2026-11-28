// The albedo sampler every textured 3D mesh in the project reads through.
//
// It lives in an include rather than in a shader because Godot has no project-wide 3D
// texture filter -- it is BaseMaterial3D.texture_filter, per material -- so the sampler
// hint is what stops the pixel-mosaic look drifting one material at a time. Once more
// than one shader needs that hint, declaring it twice is how the two drift apart; this
// file is the one place it is written.
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap;
