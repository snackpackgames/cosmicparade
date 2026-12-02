extends GutTest
## The tangent basis the board's two shaders build by hand.
##
## The board's mesh carries no usable tangents -- a riser's UVs are degenerate, so
## `SurfaceTool.generate_tangents()` has nothing to work from -- so the shader rebuilds the
## basis per face. That puts the burden of Godot's own convention on this file: get the
## binormal's sign wrong and the relief is mirrored along one axis everywhere, which no
## render betrays, because a mirrored cobble is still a plausible cobble.
##
## So the convention is measured here rather than remembered. A quad carrying exactly the
## lid's UV scheme goes through Godot's tangent generator, and the basis it produces is what
## the shader has to agree with.
## https://github.com/snackpackgames/cosmicparade/issues/165

const LID := "res://realm/board/lid_surface.gdshader"
const RISER := "res://realm/board/riser_surface.gdshader"


## Godot's basis for a flat quad in the XZ plane with `uv = (world.x, world.z) * uv_scale`,
## which is the lid's mapping exactly. Returns [tangent, binormal].
func _godot_basis() -> Array:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(1.0, 0.0, 0.0),
		Vector3(1.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(1.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 1.0),
	]
	for corner: Vector3 in corners:
		tool.set_normal(Vector3.UP)
		tool.set_uv(Vector2(corner.x, corner.z) * BoardMaterial.RISER_UV_SCALE)
		tool.add_vertex(corner)
	tool.generate_tangents()
	var arrays: Array = tool.commit().surface_get_arrays(0)
	var packed: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var tangent := Vector3(packed[0], packed[1], packed[2])
	# Godot's own vertex shader: BINORMAL = cross(NORMAL, TANGENT) * TANGENT_W.
	return [tangent, Vector3.UP.cross(tangent) * packed[3]]


func test_godots_binormal_runs_against_the_texture_v_axis_and_not_along_it() -> void:
	var basis := _godot_basis()
	var tangent: Vector3 = basis[0]
	var binormal: Vector3 = basis[1]
	# For this mapping the surface runs +X as U grows and +Z as V grows.
	assert_almost_eq(tangent.x, 1.0, 0.001, "the tangent follows +U, which is +X here")
	assert_almost_eq(
		binormal.z,
		-1.0,
		0.001,
		"and the binormal runs against +V, which is +Z here -- this sign is the whole test"
	)


func test_both_shaders_build_the_same_basis_godot_would_have() -> void:
	# Each takes its binormal as the negation of the direction the surface runs as V grows,
	# which is what the test above measures Godot doing. A lid's V is world +Z, so its
	# binormal is -Z. A riser's V is world -Y, because its UV is built from how far the
	# fragment has fallen, so its binormal is +Y.
	assert_string_contains(
		FileAccess.get_file_as_string(LID), "vec3 binormal = vec3(0.0, 0.0, -1.0);"
	)
	assert_string_contains(
		FileAccess.get_file_as_string(RISER), "vec3 binormal = vec3(0.0, 1.0, 0.0);"
	)
	for path: String in [LID, RISER]:
		assert_false(
			FileAccess.get_file_as_string(path).contains("vec3(0.0, 0.0, 1.0)"),
			"%s: a binormal along +V mirrors the relief -- stones read dented, not domed" % path
		)
