class_name Game
extends Node
## The root a played game runs under: it owns the trip (#350). The realm stays in memory, out of
## the tree, while a parade runs, and comes back the same instance, so nothing in it is saved or
## rebuilt. Each swap happens behind a fade to black.
## https://github.com/snackpackgames/cosmicparade/issues/350

const PARADE_SCENE := preload("res://parade/parade.tscn")

## How long each fade to or from black takes.
@export var fade_seconds := 0.6

var realm: Realm
## The parade running now, or null while the player is in the realm.
var parade: Parade

# True from Sail home until the realm is back, so a second press finds nothing to do.
var _heading_home := false

@onready var _fade: ColorRect = $Fade/Black


func _ready() -> void:
	realm = $Realm
	_fade.color.a = 0.0
	realm.sail_requested.connect(sail_out)


## The ship sails out of sight, then the realm gives way to a parade on the first ground, with
## the bags marked to travel. Ignored while the ship is already away.
func sail_out() -> void:
	if realm.sailing:
		return
	realm.sailing = true
	await realm.board.mooring_node().sail_out()
	await _fade_to(1.0)
	remove_child(realm)
	parade = PARADE_SCENE.instantiate()
	parade.configure(
		load(ParadeGround.FIRST_PATH), realm.cabinet.snapshot(), Realm.TILE_ROSTER, _seeded()
	)
	parade.finished.connect(sail_home)
	add_child(parade)
	await _fade_to(0.0)


## The parade gives way to the realm, the ship sails back in to its berth, and only then does the
## realm take the result's rewards. Ignored with no parade running, or once already heading home.
func sail_home(result: PageantResult) -> void:
	if parade == null or _heading_home:
		return
	_heading_home = true
	await _fade_to(1.0)
	remove_child(parade)
	parade.queue_free()
	parade = null
	add_child(realm)
	realm.camera.make_current()
	_fade_to(0.0)
	await realm.board.mooring_node().sail_in()
	realm.come_home(result.adherents(), result.materials())
	realm.sailing = false
	_heading_home = false


# The pageant's one random number generator, seeded here and nowhere else.
func _seeded() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng


func _fade_to(alpha: float) -> void:
	if fade_seconds <= 0.0:
		_fade.color.a = alpha
		return
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, fade_seconds)
	await tween.finished


# The realm is out of the tree while a parade runs, so nothing else would free it.
func _exit_tree() -> void:
	if is_instance_valid(realm) and realm.get_parent() == null:
		realm.free()
