extends GutTest

const PATHS := [
	"res://terrain/grove_placeholder.tscn",
	"res://terrain/fall_placeholder.tscn",
	"res://terrain/rim_placeholder.tscn",
]


func _rim() -> FeatureBody:
	var body: FeatureBody = load("res://terrain/rim_placeholder.tscn").instantiate()
	add_child(body)
	return body


func test_every_feature_scene_is_a_terrain_feature_body() -> void:
	for path in PATHS:
		var body: FeatureBody = add_child_autofree(load(path).instantiate())
		assert_not_null(body, path)
		assert_eq(body.collision_layer, 512)
		assert_eq(body.collision_mask, 0)
		assert_not_null(body.get_node_or_null("CollisionShape3D") as CollisionShape3D)


func test_the_board_table_gives_each_feature_its_scene() -> void:
	var table: TerrainFeatureTable = load(TerrainFeatureTable.BOARD_PATH)
	for feature in table.features:
		assert_not_null(feature.scene, feature.feature_name)


func test_appear_grows_the_body_to_full_size() -> void:
	var body := _rim()
	body.appear()
	await wait_seconds(FeatureBody.TRANSITION + 0.1)
	assert_almost_eq(body.scale.x, 1.0, 0.0001)
	body.free()


func test_a_scale_y_set_for_a_drop_survives_the_transition() -> void:
	var body := _rim()
	body.scale.y = 3.0
	body.appear()
	await wait_seconds(FeatureBody.TRANSITION + 0.1)
	assert_almost_eq(body.scale.y, 3.0, 0.0001)
	body.free()


func test_vanish_frees_the_body_after_the_transition() -> void:
	var body := _rim()
	body.appear()
	body.vanish()
	await wait_seconds(FeatureBody.TRANSITION + 0.1)
	assert_false(is_instance_valid(body))


func test_appear_during_vanish_reverses_and_keeps_the_node() -> void:
	var body := _rim()
	autofree(body)
	body.appear()
	await wait_seconds(FeatureBody.TRANSITION + 0.05)
	body.vanish()
	await wait_seconds(FeatureBody.TRANSITION * 0.5)
	body.appear()
	await wait_seconds(FeatureBody.TRANSITION + 0.1)
	assert_true(is_instance_valid(body))
	assert_false(body.is_vanishing())
	assert_almost_eq(body.scale.x, 1.0, 0.0001)
