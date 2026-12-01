extends GutTest
## The authored hex prism: the CSG scene a maintainer opens, and what the bake makes of it.
##
## A hex's geometry used to be written by hand in `HexSpace._build_mesh`, where changing its
## shape meant editing GDScript and getting the winding right by hand -- which was wrong for
## months and no test could see it (#150). The shape is art now. This file holds the contract
## between the scene that authors it and the meshes the game draws.
## https://github.com/snackpackgames/cosmicparade/issues/165

const SOURCE := "res://assets/realm/hex_prism_source.tscn"
const LID := "res://assets/realm/hex_lid.res"
const RISER := "res://assets/realm/hex_riser.res"


## The two trees are shaped differently and deliberately. The lid is an extruded hexagon,
## because a flat cap is all the bake keeps of it. The riser is a six-sided lathe, because a
## lathe can carry a profile -- which is what lets the rim be bevelled at all; an extrusion has
## only one cross-section and cannot.
func test_the_authoring_scene_holds_one_csg_tree_per_face() -> void:
	var root: Node3D = autofree((load(SOURCE) as PackedScene).instantiate())
	for face: String in ["Lid", "Riser"]:
		var tree: CSGCombiner3D = root.get_node(face)
		assert_not_null(tree, "%s is missing" % face)
		assert_false(
			(tree.get_node("Shape") as CSGPolygon3D).smooth_faces,
			"%s must bake flat normals" % face
		)

	var lid: CSGPolygon3D = root.get_node("Lid/Shape")
	assert_eq(lid.mode, CSGPolygon3D.MODE_DEPTH, "the lid is extruded")
	assert_eq(lid.polygon.size(), 6, "the lid is a hexagon")
	# -90 about X stands the extrusion up, so `depth` runs downward and the polygon plane
	# becomes the lid's top at local y = 0.
	assert_almost_eq(lid.rotation_degrees.x, -90.0, 0.001, "the lid")

	var riser: CSGPolygon3D = root.get_node("Riser/Shape")
	assert_eq(riser.mode, CSGPolygon3D.MODE_SPIN, "the riser is a lathe, so it can hold a profile")
	assert_eq(riser.spin_sides, 6, "six sides, or it is not a hex")
	# Spin revolves around Y natively, so unlike the lid it needs no rotation at all.
	assert_almost_eq(riser.rotation_degrees.x, 0.0, 0.001, "the riser")


## The riser's profile is what decides how wide the hex is, since the bevel moved the widest
## point off the lid and onto the wall. Its furthest radius is the hex's own size.
func test_the_authored_profile_reaches_the_projects_own_hex_size() -> void:
	var root: Node3D = autofree((load(SOURCE) as PackedScene).instantiate())
	var profile: PackedVector2Array = root.get_node("Riser/Shape").polygon
	var widest := 0.0
	for point: Vector2 in profile:
		widest = maxf(widest, point.x)
	assert_almost_eq(
		widest,
		HexCoordinates.CIRCUMRADIUS,
		0.0001,
		"the authored profile must reach CIRCUMRADIUS, not a copied number"
	)


## The lid sits inside the hex, inset by the bevel. It may never reach past it.
func test_the_authored_lid_sits_inside_the_hex() -> void:
	var root: Node3D = autofree((load(SOURCE) as PackedScene).instantiate())
	for corner: Vector2 in (root.get_node("Lid/Shape") as CSGPolygon3D).polygon:
		assert_lt(
			corner.length(),
			HexCoordinates.CIRCUMRADIUS + 0.0001,
			"a lid corner reaches past the hex itself"
		)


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
	# The wall and the bevel ring, six quads each. Not a fixed count beyond that: the profile
	# is art, and adding a step to it should not fail a test about the filter.
	assert_eq(normals.size() % 36, 0, "whole rings of six quads")
	assert_gt(normals.size(), 0, "the riser baked nothing")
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


## The anti-goal: `HexCoordinates.CIRCUMRADIUS` is the single source of truth for hex size, and
## an authored mesh puts a radius in a file. Exact corner positions would be the wrong
## assertion, though -- a bevelled rim or a taper moves the top face's corners inward while the
## silhouette still meets the rim, so that test would have to be weakened on the first reshape
## and this guard would go with it. The bounding box survives every reshape worth making.
func test_the_hex_spans_the_projects_own_hex_size() -> void:
	var lid := (load(LID) as ArrayMesh).get_aabb()
	var riser := (load(RISER) as ArrayMesh).get_aabb()
	var span := HexCoordinates.CIRCUMRADIUS * 2.0
	assert_almost_eq(
		maxf(lid.size.x, riser.size.x),
		span,
		0.001,
		"the hex is not a CIRCUMRADIUS hex wide"
	)


## The lid defines the footprint and the riser may be narrower but never wider. An inset wall
## reads as the lid overhanging cut rock, which is a legitimate reshape; the reverse puts the
## collision prism and the seam band inside the art, so picking and the hex read both break.
func test_no_face_reaches_past_the_hex_itself() -> void:
	var span := HexCoordinates.CIRCUMRADIUS * 2.0
	for path: String in [LID, RISER]:
		var box := (load(path) as ArrayMesh).get_aabb()
		assert_lt(box.size.x, span + 0.001, "%s is wider than its own hex" % path)
		assert_lt(box.size.z, span + 0.001, "%s is deeper than its own hex" % path)


## Material Maker is not in CI, so `ground.ptex.sha256` is the only thing that can notice a
## stale texture bake. Godot *is* in CI and CSG bakes headlessly, so this re-bakes and compares
## instead -- which is strictly stronger, catching a hand-edited `.res` and a bake run against a
## different Godot build, not just a moved source.
func test_the_committed_meshes_are_what_the_source_bakes() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	await get_tree().process_frame
	for face: Array in [
		["Lid", HexPrismBake.KEEP_UP, LID], ["Riser", HexPrismBake.KEEP_SIDES, RISER]
	]:
		var fresh := HexPrismBake.bake(root.get_node(face[0] as String), face[1] as int)
		assert_not_null(fresh, "%s baked nothing" % face[0])
		var committed := load(face[2] as String) as ArrayMesh
		assert_eq(
			fresh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],
			committed.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],
			"%s is stale -- re-run scripts/bake-meshes.sh" % face[0]
		)


## The end-to-end form of the threshold test: whatever the source is reshaped into, every face
## the riser keeps has to give the shader a frame.
func test_every_kept_riser_face_gives_the_shader_a_frame() -> void:
	var normals: PackedVector3Array = (
		(load(RISER) as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	)
	assert_gt(normals.size(), 0, "the riser baked nothing")
	for normal: Vector3 in normals:
		# `normalize(vec2(normal.x, normal.z))` is what `riser_surface.gdshader` computes
		# first, and it is NaN when that vector is zero.
		assert_gt(
			Vector2(normal.x, normal.z).length(),
			0.01,
			"a face with no horizontal facing makes the riser shader NaN"
		)


## Godot's front faces are clockwise: a visible triangle's right-hand normal points AWAY from
## the side it is seen from, opposite to its shading normal. CSG authors this correctly, so this
## cannot fail today -- it is kept because it is the only guard if the bake pipeline is ever
## replaced, and the hex was wound inside out for months without any test noticing (#150).
func test_both_faces_are_wound_so_they_are_not_culled() -> void:
	for path: String in [LID, RISER]:
		var arrays: Array = (load(path) as ArrayMesh).surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		assert_null(arrays[Mesh.ARRAY_INDEX], "unindexed, read three at a time")
		for triangle in range(0, vertices.size(), 3):
			var right_hand := (
				(vertices[triangle + 1] - vertices[triangle])
				. cross(vertices[triangle + 2] - vertices[triangle])
				. normalized()
			)
			assert_lt(right_hand.dot(normals[triangle]), 0.0, "%s is inside out" % path)


## The hazard the runner exists to handle, and the one the spec named in "Left to the builder".
## CSG defers its mesh update, and *how long* it defers by is not ours to decide: it differs
## between an already-running tree and a `SceneTree` main loop, and a future Godot could change
## it again. So the runner retries on a budget rather than waiting a fixed number of frames,
## and this measures what CSG actually needs and asserts the budget covers it.
## https://github.com/snackpackgames/cosmicparade/issues/165
func test_the_runner_waits_long_enough_for_csg_however_long_that_is() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	var frames := 0
	while HexPrismBake.bake(root.get_node("Lid"), HexPrismBake.KEEP_UP) == null:
		frames += 1
		assert_lt(frames, 60, "CSG never produced a mesh at all")
		await get_tree().process_frame
	gut.p("CSG needed %d frame(s) in a running tree" % frames)
	assert_gt(
		HexPrismBakeRunner.MAX_FRAMES,
		frames,
		"the runner would give up before CSG is ready"
	)


## `HexSpace` divides the wall's reach by `RISER_HEIGHT` to turn it into a scale, so that
## constant and the authored `Riser/Shape.depth` are the same number written in two files. The
## spec's anti-goals name this class of defect for hex size; it applies to depth too. Deepen
## the riser in the CSG source without changing the constant and every wall overshoots `BASE_Y`.
func test_the_authored_riser_is_as_deep_as_hex_space_believes() -> void:
	var box := (load(RISER) as ArrayMesh).get_aabb()
	assert_almost_eq(
		box.size.y,
		HexSpace.RISER_HEIGHT,
		0.0001,
		"change HexSpace.RISER_HEIGHT to match the source, or the source to match it"
	)
