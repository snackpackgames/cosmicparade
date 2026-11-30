extends GutTest
## The authored hex prism: the CSG scene a maintainer opens, and what the bake makes of it.
##
## A hex's geometry used to be written by hand in `HexSpace._build_mesh`, where changing its
## shape meant editing GDScript and getting the winding right by hand -- which was wrong for
## months and no test could see it (#150). The shape is art now. This file holds the contract
## between the scene that authors it and the meshes the game draws.
## https://github.com/snackpackgames/cosmicparade/issues/165

const SOURCE := "res://assets/realm/hex_prism_source.tscn"


func test_the_authoring_scene_holds_one_csg_tree_per_face() -> void:
	var root: Node3D = autofree((load(SOURCE) as PackedScene).instantiate())
	for face: String in ["Lid", "Riser"]:
		var tree: CSGCombiner3D = root.get_node(face)
		assert_not_null(tree, "%s is missing" % face)
		var shape: CSGPolygon3D = tree.get_node("Shape")
		assert_false(shape.smooth_faces, "%s must bake flat normals" % face)
		assert_eq(shape.polygon.size(), 6, "%s is a hexagon" % face)
		# -90 about X sends +Z to -Y, so `depth` extrudes downward and the polygon
		# plane becomes the face's top at local y = 0.
		assert_almost_eq(shape.rotation_degrees.x, -90.0, 0.001, face)


func test_the_authored_hexagon_is_the_projects_own_hex() -> void:
	var root: Node3D = autofree((load(SOURCE) as PackedScene).instantiate())
	var polygon: PackedVector2Array = root.get_node("Lid/Shape").polygon
	for i in 6:
		var angle := deg_to_rad(60.0 * i)
		var expected := Vector2(cos(angle), sin(angle)) * HexCoordinates.CIRCUMRADIUS
		assert_almost_eq(polygon[i].x, expected.x, 0.0001, "corner %d x" % i)
		assert_almost_eq(polygon[i].y, expected.y, 0.0001, "corner %d y" % i)


func test_a_bake_taken_before_csg_computes_is_refused() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	# No awaited frame: CSG defers its mesh update to the end of the frame, so this is what
	# an over-eager bake script would see.
	var mesh := HexPrismBake.bake(root.get_node("Riser"), HexPrismBake.KEEP_SIDES)
	assert_null(mesh, "an empty CSG result must not bake to a mesh")


func test_the_lid_bakes_to_its_upward_face_alone() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	await get_tree().process_frame
	var mesh := HexPrismBake.bake(root.get_node("Lid"), HexPrismBake.KEEP_UP)
	var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	assert_gt(normals.size(), 0, "the lid baked nothing")
	for normal: Vector3 in normals:
		assert_gt(normal.y, 0.99, "a lid normal must point up")


func test_the_riser_bakes_to_its_wall_faces_alone() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	await get_tree().process_frame
	var mesh := HexPrismBake.bake(root.get_node("Riser"), HexPrismBake.KEEP_SIDES)
	var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	assert_eq(normals.size(), 36, "six quads, two triangles each")
	for normal: Vector3 in normals:
		# This is the contract `riser_surface.gdshader` rests on: a vertical normal makes
		# `normalize(vec2(normal.x, normal.z))` a divide by zero, and NaN from there on.
		assert_gt(Vector2(normal.x, normal.z).length(), 0.01, "a riser normal needs a facing")


## The thresholds, directly. `KEEP_SIDES` must admit a slope: a bevelled rim or a chamfer is
## neither vertical nor horizontal, and dropping it would defeat the reshape this change is for.
## Only a vertical normal is degenerate for the riser shader, so only it is dropped.
func test_the_filter_drops_only_vertical_normals() -> void:
	var bevel := Vector3(0.7, 0.7, 0.0).normalized()
	assert_true(HexPrismBake.keeps(bevel, HexPrismBake.KEEP_SIDES), "a bevel must survive")
	assert_true(HexPrismBake.keeps(Vector3.RIGHT, HexPrismBake.KEEP_SIDES), "and so must a wall")
	assert_false(HexPrismBake.keeps(Vector3.UP, HexPrismBake.KEEP_SIDES), "but not a cap")
	assert_false(HexPrismBake.keeps(Vector3.DOWN, HexPrismBake.KEEP_SIDES), "nor an underside")
	assert_true(HexPrismBake.keeps(Vector3.UP, HexPrismBake.KEEP_UP), "the lid keeps its cap")
	assert_false(HexPrismBake.keeps(bevel, HexPrismBake.KEEP_UP), "and nothing else")
