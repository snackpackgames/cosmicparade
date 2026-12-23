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

@onready var _fade: ColorRect = $Fade/Black


func _ready() -> void:
	realm = $Realm
	_fade.color.a = 0.0


## Leaves the realm for a parade on the first ground, with the bags marked to travel.
func sail_out() -> void:
	await _fade_to(1.0)
	remove_child(realm)
	parade = PARADE_SCENE.instantiate()
	parade.configure(
		load(ParadeGround.FIRST_PATH), realm.cabinet.snapshot(), Realm.TILE_ROSTER, _seeded()
	)
	add_child(parade)
	await _fade_to(0.0)


## Leaves the parade for the realm, which takes the result's rewards.
func sail_home(result: PageantResult) -> void:
	await _fade_to(1.0)
	remove_child(parade)
	parade.queue_free()
	parade = null
	add_child(realm)
	realm.camera.make_current()
	await _fade_to(0.0)
	realm.come_home(result.adherents(), result.materials())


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
