extends GutTest
## The realm's action ring: each verb's label and refusal, the vessel caption, and the chosen verb
## handed the piece the ring was opened on.

const ACTION_RING := preload("res://ui/action_ring/action_ring.tscn")
const SHRINE := preload("res://data/realm/shrine/plain_shrine.tres")
const MOSS_PLUM := preload("res://data/realm/fruit/moss_plum.tres")


func _shrine() -> BoardPiece:
	return autofree(BoardPiece.create(SHRINE, RealmState.new(RealmGeometry.new())))


func _ring_node() -> ActionRing:
	return add_child_autofree(ACTION_RING.instantiate())


func _entry(entries: Array[ActionRingEntry], action: StringName) -> ActionRingEntry:
	for entry in entries:
		if entry.action == action:
			return entry
	return null


func test_a_registered_verb_reads_its_label_and_refusal() -> void:
	var ring := RealmRing.new(_ring_node())
	ring.register(&"offer", "Offer", func(_piece: BoardPiece) -> void: pass,
		func(_piece: BoardPiece) -> String: return "No fruit")
	var entry := _entry(ring.entries_for(_shrine()), &"offer")
	assert_eq(entry.label, "Offer")
	assert_eq(entry.refusal, "No fruit")


func test_a_verb_with_no_handler_is_not_available_yet() -> void:
	var ring := RealmRing.new(_ring_node())
	var entry := _entry(ring.entries_for(_shrine()), &"carry")
	assert_eq(entry.label, "Carry")
	assert_eq(entry.refusal, RealmRing.NOT_AVAILABLE_YET)


func test_the_caption_reads_the_vessel() -> void:
	var shrine := _shrine()
	assert_eq(RealmRing.caption_for(shrine), RealmRing.EMPTY_VESSEL)
	shrine.vessel().accept_offering(MOSS_PLUM, 1)
	assert_eq(RealmRing.caption_for(shrine), "Moss Plum · 1 parade left")


func test_a_piece_without_a_vessel_has_no_caption() -> void:
	var stool := BoardPiece.create(
		load("res://data/realm/furniture/mushroom_stool.tres"), RealmState.new(RealmGeometry.new())
	)
	autofree(stool)
	assert_eq(RealmRing.caption_for(stool), "")


func test_the_chosen_verb_gets_the_piece_the_ring_opened_on() -> void:
	var node := _ring_node()
	var ring := RealmRing.new(node)
	var got: Array = []
	ring.register(&"carry", "Carry", func(piece: BoardPiece) -> void: got.append(piece))
	var shrine := _shrine()
	assert_true(ring.open_for(shrine, Vector2.ZERO))
	node.chosen.emit(&"carry")
	assert_eq(got, [shrine])


func test_a_closed_ring_hands_nothing_on() -> void:
	var node := _ring_node()
	var ring := RealmRing.new(node)
	var got: Array = []
	ring.register(&"carry", "Carry", func(piece: BoardPiece) -> void: got.append(piece))
	ring.open_for(_shrine(), Vector2.ZERO)
	node.closed.emit()
	node.chosen.emit(&"carry")
	assert_eq(got, [])
