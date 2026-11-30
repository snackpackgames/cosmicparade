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
