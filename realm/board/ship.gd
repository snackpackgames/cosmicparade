class_name Ship
extends Node3D
## The ship moored at the Shipyard Mooring: an old space whale's head coming out of a porcelain
## nautilus shell, its pectoral fins solar sails. The `Mooring` stands it at the berth and fades it;
## the ship draws its own wake and runs its own bob, so nothing outside it builds or moves its parts
## (`adr/0019`). The parts are the shapes `assets/realm/ship/ship.glb` holds, each its own node so a
## later shipyard can swap one without rebuilding the rest.
## https://github.com/snackpackgames/cosmicparade/issues/288

## The bob on the galactic wake: a slow rise and fall, with a slight pitch and roll on periods that
## never line up with it, so the motion never visibly loops. Only `Body` moves; the ship's own
## transform is the Mooring's.
const BOB_HEIGHT := 0.04
const BOB_PERIOD := 3.2
const BOB_TILT_DEGREES := 2.0
const PITCH_PERIOD := 4.7
const ROLL_PERIOD := 5.9

var _time := 0.0
var _shown := 1.0


func _process(delta: float) -> void:
	_time += delta
	var tilt := deg_to_rad(BOB_TILT_DEGREES)
	body().position.y = BOB_HEIGHT * sin(TAU * _time / BOB_PERIOD)
	body().rotation = Vector3(
		tilt * sin(TAU * _time / PITCH_PERIOD), 0.0, tilt * sin(TAU * _time / ROLL_PERIOD)
	)


## The pivot the hull, head and sails ride on, which the bob moves.
func body() -> Node3D:
	return $Body


## One of the model's parts by its authored name: `Shell`, `Head`, `EyeLeft`, `EyeRight`, `SailLeft`
## or `SailRight`. Null for a name the model does not hold.
func part(part_name: StringName) -> MeshInstance3D:
	return $Body/Model.find_child(String(part_name), true, false) as MeshInstance3D


## How shown the ship is, 0 to 1: every mesh in it, the wake included, fades together. Walked from
## the tree rather than a list, so a part added to the model later fades too.
func set_shown(amount: float) -> void:
	_shown = amount
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.transparency = 1.0 - amount
		mesh.visible = amount > 0.0


func shown() -> float:
	return _shown
