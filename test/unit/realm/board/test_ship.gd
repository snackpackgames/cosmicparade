extends GutTest
## The Mooring's ship as a scene: its parts, its bob, its wake and its fade.
## https://github.com/snackpackgames/cosmicparade/issues/288

const SHIP := preload("res://realm/board/ship.tscn")
const PARTS: Array[StringName] = [
	&"Shell", &"Head", &"EyeLeft", &"EyeRight", &"SailLeft", &"SailRight"
]
const WAKE_SHADER := "res://realm/board/wake.gdshader"


func _ship() -> Ship:
	var ship: Ship = SHIP.instantiate()
	add_child_autofree(ship)
	return ship


func _meshes(ship: Ship) -> Array[Node]:
	return ship.find_children("*", "GeometryInstance3D", true, false)


func test_the_ship_finds_every_part() -> void:
	var ship := _ship()
	for part_name in PARTS:
		assert_not_null(ship.part(part_name), "%s is missing" % part_name)


# The Mooring poses the ship; the bob is the body's own, so a re-pose never fights it.
func test_bobbing_moves_only_the_body() -> void:
	var ship := _ship()
	ship.position = Vector3(2.0, 0.05, -1.0)
	var posed := ship.transform
	var heights: Array[float] = []
	for i in 20:
		await get_tree().process_frame
		assert_lte(absf(ship.body().position.y), Ship.BOB_HEIGHT + 0.001)
		assert_eq(ship.transform, posed, "the bob never moves the ship off its berth")
		heights.append(ship.body().position.y)
	assert_ne(heights.min(), heights.max(), "the body rises and falls")


# The export carries no materials, so a part added in Blender renders default white until dressed.
func test_every_model_part_is_dressed_by_a_material_override() -> void:
	var ship := _ship()
	var parts := ship.get_node("Body/Model").find_children("*", "MeshInstance3D", true, false)
	assert_gt(parts.size(), 0, "the model holds meshes")
	for part: MeshInstance3D in parts:
		assert_not_null(part.material_override, "%s has no material_override" % part.name)


func test_set_shown_hides_every_mesh_and_the_wake() -> void:
	var ship := _ship()
	ship.set_shown(0.0)
	assert_eq(ship.shown(), 0.0)
	var meshes := _meshes(ship)
	assert_true(meshes.has(ship.get_node("Wake")), "the wake fades with the ship")
	for mesh: GeometryInstance3D in meshes:
		assert_false(mesh.visible, "%s still shows" % mesh.name)


func test_set_shown_restores_every_mesh() -> void:
	var ship := _ship()
	ship.set_shown(0.0)
	ship.set_shown(1.0)
	assert_eq(ship.shown(), 1.0)
	for mesh: GeometryInstance3D in _meshes(ship):
		assert_true(mesh.visible, "%s stays hidden" % mesh.name)
		assert_almost_eq(mesh.transparency, 0.0, 0.001)


func test_the_wake_never_collides_or_shadows() -> void:
	var wake: MeshInstance3D = _ship().get_node("Wake")
	assert_eq(wake.find_children("*", "CollisionObject3D", true, false).size(), 0)
	assert_eq(wake.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var material := wake.material_override as ShaderMaterial
	assert_not_null(material)
	if material != null:
		assert_eq(material.shader.resource_path, WAKE_SHADER)


func _settle_sails() -> void:
	await wait_seconds(Ship.UNFURL_SECONDS + 0.15)


func _assert_sail_scale(ship: Ship, scale: float) -> void:
	for sail_name in [&"SailLeft", &"SailRight"]:
		var sail := ship.part(sail_name)
		assert_almost_eq(sail.scale, Vector3.ONE * scale, Vector3.ONE * 0.01, String(sail_name))


func test_the_ship_starts_with_its_sails_folded() -> void:
	var ship := _ship()
	assert_eq(ship.sail_open_amount(), 0.0)
	assert_false(ship.is_unfurled())
	_assert_sail_scale(ship, Ship.FOLDED_SCALE)


func test_departing_opens_both_sails() -> void:
	var ship := _ship()
	ship.depart()
	await _settle_sails()
	assert_true(ship.is_unfurled())
	_assert_sail_scale(ship, 1.0)


func test_returning_folds_them_again() -> void:
	var ship := _ship()
	ship.depart()
	await _settle_sails()
	ship.return_to_berth()
	await _settle_sails()
	assert_false(ship.is_unfurled())
	assert_almost_eq(ship.sail_open_amount(), 0.0, 0.001)
	_assert_sail_scale(ship, Ship.FOLDED_SCALE)


func test_departing_twice_does_not_restart_the_unfurl() -> void:
	var ship := _ship()
	ship.depart()
	await wait_seconds(Ship.UNFURL_SECONDS / 2.0)
	var halfway := ship.sail_open_amount()
	assert_gt(halfway, 0.2, "the sails are on their way out")
	ship.depart()
	await get_tree().process_frame
	assert_gte(ship.sail_open_amount(), halfway)


func test_the_heading_follows_the_last_order() -> void:
	var ship := _ship()
	assert_false(ship.is_departing())
	ship.depart()
	assert_true(ship.is_departing(), "opening counts, before the sails are open")
	await wait_seconds(0.2)
	ship.return_to_berth()
	assert_false(ship.is_departing())


func test_departing_once_open_keeps_them_open() -> void:
	var ship := _ship()
	ship.depart()
	await _settle_sails()
	ship.depart()
	await get_tree().process_frame
	assert_almost_eq(ship.sail_open_amount(), 1.0, 0.001)


func test_returning_while_folded_stays_folded() -> void:
	var ship := _ship()
	ship.return_to_berth()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_almost_eq(ship.sail_open_amount(), 0.0, 0.001)
	_assert_sail_scale(ship, Ship.FOLDED_SCALE)


func test_returning_mid_unfurl_folds_from_where_it_was() -> void:
	var ship := _ship()
	ship.depart()
	await wait_seconds(Ship.UNFURL_SECONDS / 2.0)
	var halfway := ship.sail_open_amount()
	assert_gt(halfway, 0.2, "the sails are on their way out")
	ship.return_to_berth()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_lt(ship.sail_open_amount(), halfway, "the sails turn back, never jump open")
	assert_lt(ship.sail_open_amount(), 1.0)


func test_departing_mid_fold_opens_from_where_it_was() -> void:
	var ship := _ship()
	ship.depart()
	await _settle_sails()
	ship.return_to_berth()
	await wait_seconds(Ship.UNFURL_SECONDS / 2.0)
	var halfway := ship.sail_open_amount()
	assert_between(halfway, 0.1, 0.9, "the sails are part-way folded")
	ship.depart()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_gt(ship.sail_open_amount(), halfway, "the sails rise from where they were")


func test_the_unfurl_takes_its_time() -> void:
	var player: AnimationPlayer = _ship().get_node("AnimationPlayer")
	assert_almost_eq(player.get_animation(&"unfurl").length, Ship.UNFURL_SECONDS, 0.001)


func _shader_of(ship: Ship, part_name: StringName) -> String:
	var material := ship.part(part_name).material_override as ShaderMaterial
	if material == null:
		return ""
	return material.shader.resource_path


func test_each_part_wears_its_own_shader() -> void:
	var ship := _ship()
	assert_eq(_shader_of(ship, &"Shell"), "res://realm/board/porcelain.gdshader")
	assert_eq(_shader_of(ship, &"Head"), "res://realm/board/whale_skin.gdshader")
	assert_eq(_shader_of(ship, &"SailLeft"), "res://realm/board/solar_sail.gdshader")
	assert_eq(_shader_of(ship, &"SailRight"), "res://realm/board/solar_sail.gdshader")


func test_the_eyes_are_dark_and_glossy() -> void:
	var ship := _ship()
	for eye_name in [&"EyeLeft", &"EyeRight"]:
		var material := ship.part(eye_name).material_override as StandardMaterial3D
		assert_not_null(material, String(eye_name))
		if material != null:
			assert_lt(material.albedo_color.v, 0.2)
			assert_lt(material.roughness, 0.3)


func _sail_glow(ship: Ship, sail_name: StringName) -> float:
	var material := ship.part(sail_name).material_override as ShaderMaterial
	return material.get_shader_parameter("unfurl") if material != null else -1.0


func test_an_open_sail_glows() -> void:
	var ship := _ship()
	ship.depart()
	await _settle_sails()
	for sail_name in [&"SailLeft", &"SailRight"]:
		assert_almost_eq(_sail_glow(ship, sail_name), 1.0, 0.01, String(sail_name))


func test_a_folded_sail_is_dim() -> void:
	var ship := _ship()
	for sail_name in [&"SailLeft", &"SailRight"]:
		assert_almost_eq(_sail_glow(ship, sail_name), 0.0, 0.01, String(sail_name))


# A shader's `ALPHA` starts as the instance's fade (`GeometryInstance3D.transparency`); a sail that
# assigned it outright would stay fully drawn through the whole fade and vanish at the end. No test
# can read a shader's output, so this reads how the sail shader writes it.
func test_the_sails_keep_the_fade_they_are_given() -> void:
	var code := (load("res://realm/board/solar_sail.gdshader") as Shader).code
	assert_true(code.contains("ALPHA *="), "the sail scales the fade it was given")
	var assigns := RegEx.create_from_string("ALPHA\\s*=[^=]").search(code)
	assert_null(assigns, "the sail never overwrites ALPHA")


# An editor save applies `RESET` first, so scrubbing `unfurl` and saving cannot write the sails'
# pose into the scene as overrides. It holds the open pose with the glow off.
# https://github.com/snackpackgames/cosmicparade/issues/302
func test_reset_holds_the_open_pose_with_the_glow_off() -> void:
	var player: AnimationPlayer = _ship().get_node("AnimationPlayer")
	assert_true(player.has_animation(&"RESET"), "the ship has a RESET animation")
	var reset := player.get_animation(&"RESET")
	for sail_name in ["SailLeft", "SailRight"]:
		var sail_path := "Body/Model/%s" % sail_name
		var rotation_track := reset.find_track(NodePath(sail_path + ":rotation"), Animation.TYPE_VALUE)
		var scale_track := reset.find_track(NodePath(sail_path + ":scale"), Animation.TYPE_VALUE)
		assert_gte(rotation_track, 0, "%s rotation" % sail_name)
		assert_gte(scale_track, 0, "%s scale" % sail_name)
		assert_eq(reset.track_get_key_value(rotation_track, 0), Vector3.ZERO)
		assert_eq(reset.track_get_key_value(scale_track, 0), Vector3.ONE)
	var glow := reset.find_track(
		NodePath("Body/Model/SailLeft:material_override:shader_parameter/unfurl"), Animation.TYPE_VALUE
	)
	assert_gte(glow, 0, "the unfurl glow")
	assert_eq(reset.track_get_key_value(glow, 0), 0.0)


func test_the_wake_shader_hull_follows_the_wake_node() -> void:
	var ship: Ship = SHIP.instantiate()
	var wake: MeshInstance3D = ship.get_node("Wake")
	wake.position = Vector3(0.3, 0.005, -1.1)
	add_child_autofree(ship)
	var material: ShaderMaterial = wake.material_override
	assert_eq(material.get_shader_parameter(&"hull"), Vector2(-0.3, 1.1))


func test_the_pick_body_is_on_the_ship_layer_and_masks_nothing() -> void:
	var pick: StaticBody3D = _ship().get_node("Pick")
	assert_eq(pick.collision_layer, 1 << 3)
	assert_eq(pick.collision_mask, 0)


func _camera_above(ship: Ship, offset_x: float) -> Camera3D:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.global_position = ship.global_position + Vector3(offset_x, 10.0, 0.0)
	camera.look_at(ship.global_position + Vector3(offset_x, 0.0, 0.0), Vector3.FORWARD)
	return camera


func test_a_pointer_over_the_hull_is_under_the_ship_and_one_beside_it_is_not() -> void:
	var ship := _ship()
	await wait_physics_frames(2)
	var over := _camera_above(ship, 0.0)
	assert_true(ship.is_under_pointer(over, get_viewport().get_visible_rect().size / 2.0))
	var beside := _camera_above(ship, 6.0)
	assert_false(ship.is_under_pointer(beside, get_viewport().get_visible_rect().size / 2.0))
	ship.set_shown(0.0)
	await wait_physics_frames(2)
	assert_false(ship.is_under_pointer(over, get_viewport().get_visible_rect().size / 2.0))
