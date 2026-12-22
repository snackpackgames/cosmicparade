class_name FusionSpace
extends Node3D
## One square or triangle between hexes on the parade ground. It is never a place, so it has no
## collider; it only shows what its hexes fuse (#346): lit in the fusion's colour, blighted when
## every one of its hexes is, and whitened by the carry preview.
## https://github.com/snackpackgames/cosmicparade/issues/346

const CLEAN := Color("a49c8c")
const GLOW_AMOUNT := 0.7

var shape: ParadeShape
var tint := Color.TRANSPARENT
var lit := false
var blighted := false
var previewed := false

var _material := StandardMaterial3D.new()

@onready var _slab: MeshInstance3D = $Slab


## Before `add_child`: the shape this node draws. It stands at the shape's centre.
func configure(new_shape: ParadeShape) -> void:
	shape = new_shape
	position = centre_of(new_shape)


static func centre_of(of_shape: ParadeShape) -> Vector3:
	var middle := Vector3.ZERO
	for hex in of_shape.hexes:
		middle += ParadeLattice.center_of(hex)
	return middle / of_shape.hexes.size()


func _ready() -> void:
	var ring := PackedVector3Array()
	for corner in ParadeLattice.corners_of(shape):
		ring.append(corner - position)
	_slab.mesh = SlabMesh.of(SlabMesh.inset(ring, ParadeSpace.INSET), ParadeSpace.TOP)
	_material.roughness = 0.8
	_slab.material_override = _material
	_paint()


func show_state(new_tint: Color, is_lit: bool, is_blighted: bool, is_previewed: bool) -> void:
	tint = new_tint
	lit = is_lit
	blighted = is_blighted
	previewed = is_previewed
	_paint()


func _paint() -> void:
	if not is_node_ready():
		return
	var colour := CLEAN
	var glow := Color.BLACK
	if blighted:
		colour = ParadeSpace.BLIGHT
		glow = ParadeSpace.BLIGHT_GLOW
	elif lit:
		colour = Color(tint, 1.0)
		glow = colour * GLOW_AMOUNT
	if previewed:
		colour = colour.lerp(Color.WHITE, ParadeSpace.PREVIEW_AMOUNT)
	_material.albedo_color = colour
	_material.emission_enabled = glow != Color.BLACK
	_material.emission = glow
