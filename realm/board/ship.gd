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
## The fins are solar sails: folded at the berth, swept back along the body at a quarter of their
## size, and opened over `UNFURL_SECONDS` when the ship departs the realm. The open pose is the one
## the model is authored in; the `unfurl` animation in `ship.tscn` runs from folded to open.
const UNFURL_SECONDS := 1.6
const FOLDED_SCALE := 0.25
const UNFURL := &"unfurl"

## The physics layer the ship's pick body sits on, `ship` in `project.godot`: bit 4, value 8.
const PICK_MASK := 8
const PICK_RAY_LENGTH := 1000.0

var _time := 0.0
var _shown := 1.0
# Where the sails rest once the animation stops (the player then has no position to read), and
# where the one in flight is heading: 0 folded, 1 open.
var _sails_rest := 0.0
var _sails_heading := 0.0


func _ready() -> void:
	_wake_material().set_shader_parameter(
		&"hull", Vector2(-$Wake.position.x, -$Wake.position.z)
	)
	_sails().assigned_animation = UNFURL
	_sails().seek(0.0, true)
	_sails().animation_finished.connect(_on_sails_finished)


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


## Opens the sails, from wherever they are; a ship already open, or opening, carries on.
func depart() -> void:
	if is_unfurled():
		return
	_sails_heading = 1.0
	_sails().play(UNFURL)


## Folds the sails, from wherever they are; a ship already folded stays folded.
func return_to_berth() -> void:
	_sails_heading = 0.0
	if is_zero_approx(sail_open_amount()):
		_sails().stop()
		_sails_rest = 0.0
		return
	# `play_backwards` from the current position, never from the end: a ship still opening folds
	# back from where its sails have reached.
	_sails().play_backwards(UNFURL)


## Whether the sails are open or on their way open; false once they are folded or folding.
func is_departing() -> bool:
	return _sails_heading == 1.0


func is_unfurled() -> bool:
	return is_equal_approx(sail_open_amount(), 1.0)


## How far open the sails are, 0 folded to 1 open, read from the animation's position.
func sail_open_amount() -> float:
	if not _sails().is_playing():
		return _sails_rest
	return clampf(_sails().current_animation_position / UNFURL_SECONDS, 0.0, 1.0)


## How shown the ship is, 0 to 1: every mesh in it, the wake included, fades together. Walked from
## the tree rather than a list, so a part added to the model later fades too.
func set_shown(amount: float) -> void:
	_shown = amount
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.transparency = 1.0 - amount
		mesh.visible = amount > 0.0
	$Pick/Shape.disabled = amount <= 0.0


func shown() -> float:
	return _shown


## Whether the pointer's ray hits the moored ship's hull; never while the ship is gone.
func is_under_pointer(camera: Camera3D, screen_point: Vector2) -> bool:
	var origin := camera.project_ray_origin(screen_point)
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + camera.project_ray_normal(screen_point) * PICK_RAY_LENGTH
	)
	query.collision_mask = PICK_MASK
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == $Pick


func _on_sails_finished(_animation: StringName) -> void:
	_sails_rest = _sails_heading


func _wake_material() -> ShaderMaterial:
	return $Wake.material_override


func _sails() -> AnimationPlayer:
	return $AnimationPlayer
