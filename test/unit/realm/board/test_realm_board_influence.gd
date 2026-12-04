extends GutTest
## What the board hands each hex to show its influence. Split from `test_realm_board.gd` to keep it
## under the public-method cap in `.gdlintrc`.
## https://github.com/snackpackgames/cosmicparade/issues/186

const BOARD_SCENE := preload("res://realm/board/realm_board.tscn")
const CORE_HEXES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]


func _board(zones: Array[InfluenceZone]) -> RealmBoard:
	var board: RealmBoard = add_child_autofree(BOARD_SCENE.instantiate())
	board.zones = zones
	board.set_layout(CORE_HEXES, [] as Array[PlacedWing], null)
	return board



func test_rebuild_colours_each_hex_by_its_first_matched_effect() -> void:
	var forest := load("res://data/realm/influence_effect/forest.tres") as InfluenceEffect
	var entry := InfluenceEffectEntry.new()
	entry.domains.assign([Domain.Kind.FOREST])
	entry.effect = forest
	var table := InfluenceEffectTable.new()
	table.entries.assign([entry])
	var zones: Array[InfluenceZone] = [
		InfluenceZone.project(Domain.Kind.FOREST, [Vector2i.ZERO] as Array[Vector2i], 0)
	]
	var board := _board(zones)
	board.effect_table = table
	board.rebuild(CORE_HEXES)
	var lid := board.hex_space(Vector2i.ZERO).get_node("Lid") as MeshInstance3D
	assert_eq(lid.get_instance_shader_parameter("influence_color"), forest.color)
	assert_almost_eq(lid.get_instance_shader_parameter("influence_strength"), 0.55, 0.0001)
	var bare := board.hex_space(Vector2i(1, 0)).get_node("Lid") as MeshInstance3D
	assert_almost_eq(bare.get_instance_shader_parameter("influence_strength"), 0.0, 0.0001)


func test_set_influence_layers_reaches_both_shared_materials() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.set_influence_layers(BoardMaterial.LAYER_SEAMS)
	assert_eq(board.influence_layers(), BoardMaterial.LAYER_SEAMS)
	for face in ["Lid", "Riser"]:
		var mesh := board.hex_space(Vector2i.ZERO).get_node(face) as MeshInstance3D
		assert_eq((mesh.material_override as ShaderMaterial).get_shader_parameter(
				"influence_layers"), BoardMaterial.LAYER_SEAMS)


func test_every_hex_still_shares_one_lid_and_one_riser_material() -> void:
	var board := _board([] as Array[InfluenceZone])
	var first := board.hex_space(Vector2i.ZERO)
	var other := board.hex_space(Vector2i(1, 0))
	assert_same((first.get_node("Lid") as MeshInstance3D).material_override,
			(other.get_node("Lid") as MeshInstance3D).material_override)
	assert_same((first.get_node("Riser") as MeshInstance3D).material_override,
			(other.get_node("Riser") as MeshInstance3D).material_override)
