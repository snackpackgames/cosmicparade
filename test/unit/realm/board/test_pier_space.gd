extends GutTest
## The Mooring pier's hex: a thin plank deck rather than a stone prism, still a board hex.
## https://github.com/snackpackgames/cosmicparade/issues/285

const SCENE := preload("res://realm/board/pier_space.tscn")
const HEX := Vector2i(4, -2)


func _space(depth: int) -> PierSpace:
	var space: PierSpace = add_child_autofree(SCENE.instantiate())
	space.configure(HEX, BoardMaterial.create_pier_deck(), BoardMaterial.create_pier_edge(),
			Vector2i.ZERO)
	space.set_depth(depth)
	return space


func test_a_pier_space_is_a_hex_space_on_realm_space() -> void:
	var space := _space(0)
	assert_true(space is HexSpace)
	assert_eq(space.collision_layer & 1, 1, "on realm_space")
	assert_eq(space.hex, HEX)


func test_its_wall_is_the_deck_thickness_at_any_depth() -> void:
	for depth in [0, 1, 3]:
		var space := _space(depth)
		var riser := space.get_node("%Riser") as MeshInstance3D
		assert_almost_eq(
			riser.scale.y * HexSpace.RISER_HEIGHT, PierSpace.DECK_THICKNESS, 0.0001, "depth %d" % depth
		)


func test_its_deck_rises_with_depth_like_any_hex() -> void:
	var space := _space(2)
	assert_almost_eq(space.top_height(), Elevation.height_for_depth(2), 0.0001)
	assert_almost_eq(space.position.y, Elevation.height_for_depth(2), 0.0001)


func test_its_collider_is_the_deck_slab() -> void:
	var space := _space(2)
	var shape: ConvexPolygonShape3D = space.get_node("CollisionShape3D").shape
	assert_eq(shape.points.size(), 12)
	for point: Vector3 in shape.points:
		var at_top := is_equal_approx(point.y, 0.0)
		var at_bottom := is_equal_approx(point.y, -PierSpace.DECK_THICKNESS)
		assert_true(at_top or at_bottom, "%s is on the slab" % point)


func test_a_deck_turns_one_sixth_per_step() -> void:
	for steps in 6:
		var stem := HexCoordinates.center_of(HexCoordinates.rotate(Vector2i(0, 1), steps))
		var turned := Vector2(stem.x, stem.z).rotated(PierSpace.deck_turn_for(steps))
		assert_almost_eq(turned.x, 0.0, 0.0001, "steps %d lands on +V" % steps)
		assert_gt(turned.y, 0.0, "steps %d points along +V, not against it" % steps)


func test_configure_deck_sets_the_lids_turn() -> void:
	var space := _space(0)
	space.configure_deck(2)
	var lid := space.get_node("%Lid") as MeshInstance3D
	assert_almost_eq(
		float(lid.get_instance_shader_parameter("deck_turn")), PierSpace.deck_turn_for(2), 0.0001
	)


func test_influence_reaches_the_deck_without_errors() -> void:
	var space := _space(0)
	space.show_influence(Color.RED, 0.8, true)
	var lid := space.get_node("%Lid") as MeshInstance3D
	assert_eq(lid.get_instance_shader_parameter("influence_strength"), 0.8)
