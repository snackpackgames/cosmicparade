class_name SpiritLayer
extends Node3D
## The nodes that stand for the circle's spirits, kept in step with it after a tick or a summon.
## It never moves a spirit between states; `SpiritCircle` does that. A spirit's node is kept
## across a sync, so a summoned visitor walks on where it stood.
## https://github.com/snackpackgames/cosmicparade/issues/276

const SPIRIT_SCENE := preload("res://spirits/spirit.tscn")

var _nodes: Dictionary[SpiritRecord, Spirit] = {}


func sync(circle: SpiritCircle, ground: SpiritGround, altar_hexes: Array[Vector2i]) -> void:
	var wanted: Dictionary[SpiritRecord, bool] = {}
	for record in circle.records:
		var as_outline := record.outline_shrine != null
		if not as_outline and not record.is_present():
			continue
		wanted[record] = true
		var node: Spirit = _nodes.get(record)
		if node != null and node.outline != as_outline:
			_free(record)
			node = null
		if node == null:
			node = _build(record, ground, as_outline, altar_hexes)
		else:
			node.refresh()
	for record in _nodes.keys():
		if not wanted.has(record):
			_free(record)


func spirit_for(record: SpiritRecord) -> Spirit:
	return _nodes.get(record)


func spirits() -> Array[Spirit]:
	var result: Array[Spirit] = []
	for node: Spirit in _nodes.values():
		result.append(node)
	return result


## The spirit standing on the hex, nearest its centre.
func spirit_on_hex(hex: Vector2i) -> Spirit:
	var best: Spirit = null
	var best_distance := INF
	for node: Spirit in _nodes.values():
		if node.hex() != hex:
			continue
		var distance: float = node.position.distance_squared_to(
			HexCoordinates.center_of(hex) + Vector3(0.0, node.position.y, 0.0)
		)
		if distance < best_distance:
			best_distance = distance
			best = node
	return best


## The spirit a ray through the screen point hits on the spirit layer.
func spirit_under_pointer(camera: Camera3D, point: Vector2) -> Spirit:
	var from := camera.project_ray_origin(point)
	var to := from + camera.project_ray_normal(point) * 1000.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 << 16)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var body: Node = hit.collider
	return body.get_parent() as Spirit


func _build(
	record: SpiritRecord, ground: SpiritGround, as_outline: bool, altar_hexes: Array[Vector2i]
) -> Spirit:
	var node: Spirit = SPIRIT_SCENE.instantiate()
	add_child(node)
	node.configure(record, ground, as_outline)
	var hex := _first_hex(record, ground, as_outline, altar_hexes)
	node.position = HexCoordinates.center_of(hex)
	if not as_outline:
		node.position.y = ground.height_at(hex)
	_nodes[record] = node
	return node


func _first_hex(
	record: SpiritRecord, ground: SpiritGround, as_outline: bool, altar_hexes: Array[Vector2i]
) -> Vector2i:
	if as_outline:
		return ground.beyond_edge(record.outline_shrine.hexes[0])
	if record.state == SpiritRecord.State.SUMMONED and not altar_hexes.is_empty():
		return altar_hexes[0]
	if record.shrine != null and not record.shrine.hexes.is_empty():
		return record.shrine.hexes[0]
	return Vector2i.ZERO


func _free(record: SpiritRecord) -> void:
	var node: Spirit = _nodes[record]
	_nodes.erase(record)
	remove_child(node)
	node.queue_free()
