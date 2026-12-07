extends GutTest
## What a piece offers on its action ring: the verbs its recipe lists, or none.


func test_a_definition_without_actions_offers_none() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var piece := BoardPiece.create(load("res://data/realm/furniture/mushroom_stool.tres"), state)
	assert_eq(piece.actions(), [] as Array[StringName])
	piece.free()


func test_the_altar_offers_summon_fire_lustre_and_carry() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var piece := BoardPiece.create(load("res://data/realm/altar/altar.tres"), state)
	assert_eq(piece.actions(), [&"summon", &"fire", &"lustre", &"carry"] as Array[StringName])
	piece.free()


func test_actions_is_a_copy() -> void:
	var state := RealmState.new(RealmGeometry.new())
	var piece := BoardPiece.create(load("res://data/realm/altar/altar.tres"), state)
	piece.actions().clear()
	assert_eq(piece.actions().size(), 4)
	piece.free()
