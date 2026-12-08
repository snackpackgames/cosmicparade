class_name CameraBounds
extends Node
## Keeps its parent `RealmCamera`'s ground point within `radius` of the origin. It runs after the
## behaviours that move the rig (a higher `process_priority`, set in the scene), so a move never
## shows outside the bounds for a frame. The realm sets `radius` from its board; this node never
## reads the board itself.

## How much of the board's full reach the ground point may cover. The camera sees well past its
## ground point, so 60% still brings the edge hexes into view without drifting out over space.
const REACH := 0.6

var radius := INF


## 60% of the furthest hex centre of `hexes` plus one hex step.
static func radius_for(hexes: Array[Vector2i]) -> float:
	var furthest := 0.0
	for hex in hexes:
		furthest = maxf(furthest, HexCoordinates.center_of(hex).length())
	return (furthest + sqrt(3.0) * HexCoordinates.CIRCUMRADIUS) * REACH


func _process(_delta: float) -> void:
	apply()


func apply() -> void:
	var rig: Node3D = get_parent()
	var ground := Vector2(rig.position.x, rig.position.z)
	if ground.length() <= radius:
		return
	ground = ground.limit_length(radius)
	rig.position = Vector3(ground.x, 0.0, ground.y)
