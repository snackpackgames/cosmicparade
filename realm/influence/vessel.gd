class_name Vessel
extends Node3D
## What a shrine holds right now. Runtime state, never authored: a spec is shared by every
## instance and what is in a vessel is per-placement. It draws its own fruit, a sphere in the
## fruit's domain colour, seen exactly while it holds one (adr/0019); the piece only says where its
## top is.
## https://github.com/snackpackgames/cosmicparade/issues/135
## https://github.com/snackpackgames/cosmicparade/issues/275

const FRUIT_RADIUS := 0.18
const FRUIT_RISE := 0.2

var offering: Fruit
var parades_left: int = 0

var _fruit := MeshInstance3D.new()


func _init() -> void:
	top_level = true
	var sphere := SphereMesh.new()
	sphere.radius = FRUIT_RADIUS
	sphere.height = FRUIT_RADIUS * 2.0
	_fruit.mesh = sphere
	_fruit.position = Vector3(0.0, FRUIT_RISE, 0.0)
	_fruit.visible = false
	add_child(_fruit)


## Stands the vessel on the top of its shrine, in board coordinates.
func place_at(top: Vector3) -> void:
	position = top


func fruit_mesh() -> MeshInstance3D:
	return _fruit


func holds_offering() -> bool:
	return offering != null


## `parades` of -1 means the fruit's full duration.
func accept_offering(fruit: Fruit, parades: int = -1) -> void:
	offering = fruit
	parades_left = fruit.lasts if parades < 0 else parades
	_show_fruit()


## One parade passes. True when the offering lapsed and the vessel emptied.
func count_down() -> bool:
	if offering == null:
		return false
	parades_left -= 1
	if parades_left > 0:
		return false
	empty()
	return true


func empty() -> void:
	offering = null
	parades_left = 0
	_show_fruit()


func _show_fruit() -> void:
	_fruit.visible = offering != null
	if offering == null:
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = InfluenceEffect.colour_of(offering.domain)
	_fruit.material_override = material
