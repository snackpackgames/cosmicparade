extends GutTest
## Offering at a shrine: its ring offers Offer, Pull out and Carry, Offer opens the fruit picker,
## and the fruit shows on the shrine.
## https://github.com/snackpackgames/cosmicparade/issues/275

const REALM_SCENE := preload("res://realm/realm.tscn")
const WEST := Vector2i(-2, 0)


func _realm() -> Realm:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	return realm


func _moss_plum() -> Fruit:
	return load("res://data/realm/fruit/moss_plum.tres")


func _ember_fig() -> Fruit:
	return load("res://data/realm/fruit/ember_fig.tres")


func _warden(realm: Realm) -> SpiritRecord:
	return realm.circle.record_for(load("res://data/spirits/spirit/moss_warden.tres"))


# An empty shrine standing at WEST with the cursor on it.
func _shrine(realm: Realm) -> BoardPiece:
	var piece := BoardPiece.create(realm.STOCK_SHRINE, realm.state)
	piece.set_pose(0, [WEST] as Array[Vector2i])
	realm.state.place(piece)
	realm.pieces.add_child(piece)
	realm.cursor.aim_at(WEST)
	return piece


func _press(realm: Realm, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	realm._unhandled_input(event)


func _ring_labels(realm: Realm) -> Array[String]:
	var labels: Array[String] = []
	for child in realm.action_ring.get_children():
		if child is Button:
			labels.append(child.text)
	return labels


func _ring_button(realm: Realm, label: String) -> Button:
	for child in realm.action_ring.get_children():
		if child is Button and child.text == label:
			return child
	return null


# Chooses a verb by pressing its button, which closes the ring the way the player's press does.
func _choose(realm: Realm, label: String) -> void:
	_ring_button(realm, label).pressed.emit()


# Offer through the ring and the picker, the way the player does.
func _offer_through_ring(realm: Realm, fruit: Fruit) -> void:
	realm.open_ring_under_cursor()
	_choose(realm, "Offer")
	realm.fruit_picker.row_for(fruit).pressed.emit()


func test_a_shrine_opens_offer_pull_out_and_carry() -> void:
	var realm := await _realm()
	_shrine(realm)
	assert_true(realm.open_ring_under_cursor())
	assert_eq(_ring_labels(realm), ["Offer", "Pull out", "Carry"] as Array[String])


func test_lift_or_place_over_a_shrine_opens_its_ring() -> void:
	var realm := await _realm()
	_shrine(realm)
	_press(realm, &"realm_lift_or_place")
	assert_true(realm.is_ring_open())
	assert_false(realm.carry.is_carrying())


func test_carry_lifts_the_shrine() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	realm.open_ring_under_cursor()
	_choose(realm, "Carry")
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.carry.carriable, shrine.carriable())


func test_an_empty_shrine_reads_empty() -> void:
	var realm := await _realm()
	_shrine(realm)
	realm.open_ring_under_cursor()
	assert_eq(realm.action_ring.caption(), "Empty")


func test_a_piece_with_no_vessel_has_no_caption() -> void:
	var realm := await _realm()
	realm.cursor.aim_at(Vector2i.ZERO)
	realm.open_ring_under_cursor()
	assert_eq(realm.action_ring.caption(), "", "the Altar holds no offering")


func test_pull_out_is_disabled_on_an_empty_shrine() -> void:
	var realm := await _realm()
	_shrine(realm)
	realm.open_ring_under_cursor()
	var pull_out := _ring_button(realm, "Pull out")
	assert_true(pull_out.disabled)
	assert_eq(pull_out.tooltip_text, "Empty")


func test_offer_opens_the_picker_and_a_choice_fills_the_shrine() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	var plum := _moss_plum()
	realm.open_ring_under_cursor()
	_choose(realm, "Offer")
	assert_true(realm.fruit_picker.is_open())
	assert_true(realm.is_modal_open())
	realm.fruit_picker.row_for(plum).pressed.emit()
	assert_false(realm.fruit_picker.is_open(), "choosing closes the picker")
	assert_false(realm.is_modal_open())
	assert_eq(shrine.vessel().offering, plum)
	assert_eq(shrine.vessel().parades_left, 3)
	assert_eq(realm.fruit_stock.whole(plum), 3)
	realm.open_ring_under_cursor()
	assert_eq(realm.action_ring.caption(), "Moss Plum · 3 parades left")


func test_the_caption_reads_one_parade_left() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	shrine.vessel().accept_offering(_moss_plum(), 1)
	realm.open_ring_under_cursor()
	assert_eq(realm.action_ring.caption(), "Moss Plum · 1 parade left")


func test_an_offer_raises_the_ground_at_once_but_judges_nobody() -> void:
	var realm := await _realm()
	_shrine(realm)
	_offer_through_ring(realm, _moss_plum())
	assert_eq(realm.board.zones.size(), realm.state.zones().size(), "the board sees the zone")
	assert_eq(_warden(realm).state, SpiritRecord.State.UNMET, "spirits move only on a parade")


func test_a_full_shrine_swaps_and_returns_the_old_fruit_part_used() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	var plum := _moss_plum()
	_offer_through_ring(realm, plum)
	realm.pass_parade()
	_offer_through_ring(realm, _ember_fig())
	assert_eq(shrine.vessel().offering, _ember_fig())
	assert_eq(realm.fruit_stock.spare(plum), 2)
	assert_eq(realm.fruit_stock.whole(plum), 3)


func test_offering_the_same_fruit_again_swaps_and_merges() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	var plum := _moss_plum()
	realm.offer(shrine, plum)
	realm.pass_parade()
	realm.offer(shrine, plum)
	assert_eq(realm.fruit_stock.whole(plum), 2)
	assert_eq(realm.fruit_stock.spare(plum), 2)
	assert_eq(shrine.vessel().parades_left, 3)


func test_an_offer_with_no_whole_fruit_uses_the_spare_parades() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	var plum := _moss_plum()
	realm.fruit_stock.refill([plum] as Array[Fruit], 0)
	realm.fruit_stock.give_back(plum, 2)
	realm.offer(shrine, plum)
	assert_eq(shrine.vessel().parades_left, 2)
	realm.open_ring_under_cursor()
	assert_eq(realm.action_ring.caption(), "Moss Plum · 2 parades left")


func test_pull_out_returns_the_fruit() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	var plum := _moss_plum()
	realm.offer(shrine, plum)
	realm.open_ring_under_cursor()
	assert_false(_ring_button(realm, "Pull out").disabled)
	_choose(realm, "Pull out")
	assert_false(shrine.vessel().holds_offering())
	assert_eq(realm.fruit_stock.whole(plum), 4, "three parades merge back into a whole fruit")
	assert_eq(realm.fruit_stock.spare(plum), 0)


func test_pulling_out_sends_the_visitor_away_on_the_next_parade() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	realm.offer(shrine, _moss_plum())
	realm.pass_parade()
	assert_eq(_warden(realm).state, SpiritRecord.State.VISITING)
	realm.pull_out_offering(shrine)
	assert_eq(_warden(realm).state, SpiritRecord.State.VISITING, "not until the parade")
	realm.pass_parade()
	assert_eq(_warden(realm).state, SpiritRecord.State.AWAY)


func test_the_fruit_shows_only_while_held() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	var fruit_mesh := shrine.vessel().fruit_mesh()
	assert_false(fruit_mesh.visible)
	realm.offer(shrine, _moss_plum())
	assert_true(fruit_mesh.visible)
	var material: StandardMaterial3D = fruit_mesh.material_override
	assert_eq(material.albedo_color, TileColours.domain(Domain.Kind.FOREST))
	realm.pull_out_offering(shrine)
	assert_false(fruit_mesh.visible)


func test_the_fruit_sits_above_the_shrine() -> void:
	var realm := await _realm()
	var shrine := _shrine(realm)
	realm.offer(shrine, _moss_plum())
	var sphere: SphereMesh = shrine.vessel().fruit_mesh().mesh
	assert_almost_eq(sphere.radius, 0.18, 0.001)
	var centre := HexCoordinates.center_of(WEST)
	var fruit_position := shrine.vessel().fruit_mesh().global_position
	assert_almost_eq(fruit_position.x, centre.x, 0.001)
	assert_almost_eq(fruit_position.z, centre.z, 0.001)
	var top := Elevation.height_at(WEST, realm.state.zones()) + PrismStack.PRISM_HEIGHT
	assert_almost_eq(fruit_position.y, top + 0.2, 0.001)


func test_realm_input_is_ignored_while_the_picker_is_open() -> void:
	var realm := await _realm()
	_shrine(realm)
	realm.open_ring_under_cursor()
	_choose(realm, "Offer")
	var before := realm.cursor.targeted_hex
	_press(realm, &"realm_target_right")
	assert_eq(realm.cursor.targeted_hex, before)
