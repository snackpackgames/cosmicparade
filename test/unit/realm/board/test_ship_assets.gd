extends GutTest
## The committed ship model the Mooring's `Ship` scene dresses, and the `.blend` it came from.
## https://github.com/snackpackgames/cosmicparade/issues/288

const GLB := "res://assets/realm/ship/ship.glb"
const BLEND := "res://assets/realm/ship/source/ship.blend"
const PARTS: Array[String] = ["Shell", "Head", "EyeLeft", "EyeRight", "SailLeft", "SailRight"]
## The folded ship stands within one hex at the berth.
const MOST_LENGTH := 1.8
const MOST_WIDTH := 1.3
## A sail folds about its origin, so that origin must sit where the fin meets the head.
const SAIL_ROOT_REACH := 0.15


func _model() -> Node3D:
	var scene: PackedScene = load(GLB)
	assert_not_null(scene, "no model at %s -- run scripts/bake-ship.sh" % GLB)
	if scene == null:
		return null
	var model: Node3D = scene.instantiate()
	add_child_autofree(model)
	return model


func _part(model: Node3D, part_name: String) -> MeshInstance3D:
	return model.find_child(part_name, true, false) as MeshInstance3D


func _bounds(part: MeshInstance3D) -> AABB:
	return part.global_transform * part.get_aabb()


func test_the_model_holds_every_part_by_name() -> void:
	var model := _model()
	if model == null:
		return
	for part_name in PARTS:
		assert_not_null(_part(model, part_name), "%s is missing from the model" % part_name)


# The model's sails are open, as they are authored; folded, they tuck inside the hull, so the hull
# alone is what has to fit the berth.
func test_the_folded_ship_fits_one_hex() -> void:
	var model := _model()
	if model == null:
		return
	var hull := _bounds(_part(model, "Shell")).merge(_bounds(_part(model, "Head")))
	assert_lte(maxf(hull.size.x, hull.size.z), MOST_LENGTH)
	assert_lte(minf(hull.size.x, hull.size.z), MOST_WIDTH)


# The eyes ride on the head, so an animation that turns the head alone carries them with it.
# https://github.com/snackpackgames/cosmicparade/issues/301
func test_the_eyes_are_children_of_the_head() -> void:
	var model := _model()
	if model == null:
		return
	var head := _part(model, "Head")
	for eye_name in ["EyeLeft", "EyeRight"]:
		assert_eq(_part(model, eye_name).get_parent(), head, "%s is not under Head" % eye_name)


func test_the_head_faces_forward_of_the_shell() -> void:
	var model := _model()
	if model == null:
		return
	var shell := _bounds(_part(model, "Shell"))
	var head := _bounds(_part(model, "Head"))
	assert_gt(head.get_center().z, shell.get_center().z, "the head leads, along +Z")


func test_each_sail_pivots_at_the_head() -> void:
	var model := _model()
	if model == null:
		return
	var head := _bounds(_part(model, "Head")).grow(SAIL_ROOT_REACH)
	for sail_name in ["SailLeft", "SailRight"]:
		var root := _part(model, sail_name).global_position
		assert_true(head.has_point(root), "%s pivots at %s, off the head" % [sail_name, root])


func test_the_model_still_matches_its_blend() -> void:
	# Both halves are checked for length first: `FileAccess` answers a missing file with an empty
	# string on either side, and two empty strings would agree.
	var recorded := FileAccess.get_file_as_string(BLEND + ".sha256").strip_edges()
	assert_eq(recorded.length(), 64, "no hash beside the .blend -- run scripts/bake-ship.sh")
	var actual := FileAccess.get_sha256(ProjectSettings.globalize_path(BLEND))
	assert_eq(actual.length(), 64, "no .blend at %s" % BLEND)
	assert_eq(actual, recorded, "the .blend moved and the model did not -- re-bake")
