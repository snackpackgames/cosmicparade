class_name CameraBounds
extends Node
## Keeps its parent `RealmCamera`'s ground point within `radius` of the origin. It runs after the
## behaviours that move the rig (a higher `process_priority`, set in the scene), so a move never
## shows outside the bounds for a frame. The realm sets `radius` from its board; this node never
## reads the board itself.

var radius := INF


## The furthest hex centre of `hexes`, plus one hex step, so the edge hexes can be centred.
static func radius_for(hexes: Array[Vector2i]) -> float:
	var furthest := 0.0
	for hex in hexes:
		furthest = maxf(furthest, HexCoordinates.center_of(hex).length())
	return furthest + sqrt(3.0) * HexCoordinates.CIRCUMRADIUS


func _process(_delta: float) -> void:
	apply()


func apply() -> void:
	var rig: Node3D = get_parent()
	var ground := Vector2(rig.position.x, rig.position.z)
	if ground.length() <= radius:
		return
	ground = ground.limit_length(radius)
	rig.position = Vector3(ground.x, 0.0, ground.y)
