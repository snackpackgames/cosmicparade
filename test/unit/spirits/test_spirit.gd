extends GutTest
## A spirit's tag, its roaming and its ground.
## https://github.com/snackpackgames/cosmicparade/issues/276

const REALM_SCENE := preload("res://realm/realm.tscn")
const SPIRIT_SCENE := preload("res://spirits/spirit.tscn")


func _spirit(as_outline := false) -> Dictionary:
	var realm: Realm = add_child_autofree(REALM_SCENE.instantiate())
	await wait_frames(1)
	var record := realm.circle.records[0]
	var spirit: Spirit = add_child_autofree(SPIRIT_SCENE.instantiate())
	spirit.configure(record, realm.spirit_ground, as_outline)
	spirit.rng.seed = 7
	return {"spirit": spirit, "record": record, "realm": realm}


func test_tags() -> void:
	var made := await _spirit()
	var spirit: Spirit = made.spirit
	var record: SpiritRecord = made.record
	var spirit_name := record.definition.spirit_name
	record.state = SpiritRecord.State.VISITING
	spirit.refresh()
	assert_eq(spirit.tag_text(), "◌ %s" % spirit_name)
	assert_eq(spirit.tag_colour(), Color(0.45, 0.9, 0.6))
	record.state = SpiritRecord.State.SUMMONED
	record.summon_left = 2
	spirit.refresh()
	assert_eq(spirit.tag_text(), "✦ %s · 2" % spirit_name)
	assert_eq(spirit.tag_colour(), Color(1.0, 0.8, 0.35))
	spirit.outline = true
	spirit.refresh()
	assert_eq(spirit.tag_text(), "?")
	assert_eq(spirit.tag_colour(), Color(0.8, 0.85, 1.0))


func test_the_pick_body_sits_on_layer_17() -> void:
	var made := await _spirit()
	var body: StaticBody3D = made.spirit.get_node("%PickBody")
	assert_eq(body.collision_layer, 1 << 16)
	assert_eq(body.collision_mask, 0)


func test_roaming_moves_toward_the_target_at_speed() -> void:
	var made := await _spirit()
	var spirit: Spirit = made.spirit
	made.record.state = SpiritRecord.State.VISITING
	spirit.position = Vector3.ZERO
	spirit.roam(0.5)
	var flat := Vector2(spirit.position.x, spirit.position.z)
	assert_gt(flat.length(), 0.0)
	assert_lte(flat.length(), Spirit.SPEED * 0.5 + 0.0001)


func test_roaming_eases_to_the_ground_height() -> void:
	var made := await _spirit()
	var spirit: Spirit = made.spirit
	made.record.state = SpiritRecord.State.VISITING
	spirit.position = Vector3(0, 2.0, 0)
	var ground_height: float = made.realm.spirit_ground.height_at(Vector2i.ZERO)
	var before := absf(spirit.position.y - ground_height)
	spirit.roam(0.05)
	assert_lt(absf(spirit.position.y - ground_height), before)


func test_an_outline_stays_put() -> void:
	var made := await _spirit(true)
	var spirit: Spirit = made.spirit
	spirit.position = Vector3(5, 0, 0)
	spirit.roam(1.0)
	assert_eq(spirit.position, Vector3(5, 0, 0))


func test_selecting_shows_the_ring() -> void:
	var made := await _spirit()
	var ring: MeshInstance3D = made.spirit.get_node("%SelectionRing")
	made.spirit.set_selected(true)
	assert_true(ring.visible)
	made.spirit.set_selected(false)
	assert_false(ring.visible)
