class_name Spirit
extends Node3D
## A spirit standing in the realm, built from a record's definition (`adr/0020`). It glides
## between random points on the ground its domain makes, cosmetic motion in realm time and never
## on the parade clock (`adr/0009`). An outline is the same node held still and drawn faint.
## https://github.com/snackpackgames/cosmicparade/issues/276

const SPEED := 0.9
const PAUSE_MIN := 0.8
const PAUSE_MAX := 2.5
const WANDER_RADIUS := 0.5
const HEIGHT_EASE := 8.0
const OUTLINE_ALPHA := 0.35
const VISITOR_COLOUR := Color(0.45, 0.9, 0.6)
const SUMMONED_COLOUR := Color(1.0, 0.8, 0.35)
const OUTLINE_COLOUR := Color(0.8, 0.85, 1.0)

var record: SpiritRecord
var outline: bool = false
var rng := RandomNumberGenerator.new()

var _ground: SpiritGround
var _target := Vector3.ZERO
var _has_target := false
var _pause := 0.0
var _material := StandardMaterial3D.new()

@onready var _body: MeshInstance3D = %Body
@onready var _pick_body: StaticBody3D = %PickBody
@onready var _tag: Label3D = %Tag
@onready var _ring: MeshInstance3D = %SelectionRing


func _ready() -> void:
	_pick_body.collision_layer = 1 << 16
	_pick_body.collision_mask = 0
	_ring.visible = false
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_body.material_override = _material
	_paint()


func _process(delta: float) -> void:
	roam(delta)


func configure(new_record: SpiritRecord, ground: SpiritGround, as_outline: bool) -> void:
	record = new_record
	_ground = ground
	outline = as_outline
	rng.randomize()
	if is_node_ready():
		_paint()


## Reads the record again for the tag and the body.
func refresh() -> void:
	if is_node_ready():
		_paint()


func roam(delta: float) -> void:
	if _ground == null:
		return
	if not outline:
		_walk(delta)
		position.y = lerpf(position.y, _ground.height_at(hex()), minf(1.0, delta * HEIGHT_EASE))


func hex() -> Vector2i:
	return HexCoordinates.hex_at(position)


func tag_text() -> String:
	if outline:
		return "?"
	var spirit_name := record.definition.spirit_name
	if record.state == SpiritRecord.State.SUMMONED:
		return "✦ %s · %d" % [spirit_name, record.summon_left]
	return "◌ %s" % spirit_name


func tag_colour() -> Color:
	if outline:
		return OUTLINE_COLOUR
	if record.state == SpiritRecord.State.SUMMONED:
		return SUMMONED_COLOUR
	return VISITOR_COLOUR


func set_selected(on: bool) -> void:
	_ring.visible = on


func _walk(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		return
	if not _has_target:
		_pick_target()
	var offset := Vector3(_target.x - position.x, 0.0, _target.z - position.z)
	var step := SPEED * delta
	if offset.length() <= step:
		position.x = _target.x
		position.z = _target.z
		_has_target = false
		_pause = rng.randf_range(PAUSE_MIN, PAUSE_MAX)
		return
	var moved := offset.normalized() * step
	position.x += moved.x
	position.z += moved.z


func _pick_target() -> void:
	var hexes: Array[Vector2i] = []
	if record.state != SpiritRecord.State.SUMMONED:
		hexes = _ground.hexes_of(record.definition.domain)
	if hexes.is_empty():
		hexes = _ground.all_hexes()
	_has_target = true
	if hexes.is_empty():
		_target = position
		return
	var centre := HexCoordinates.center_of(hexes[rng.randi_range(0, hexes.size() - 1)])
	var angle := rng.randf_range(0.0, TAU)
	var radius := WANDER_RADIUS * sqrt(rng.randf())
	_target = centre + Vector3(cos(angle), 0.0, sin(angle)) * radius


func _paint() -> void:
	if record == null:
		return
	var colour := record.definition.colour
	colour.a = OUTLINE_ALPHA if outline else 1.0
	_material.albedo_color = colour
	_tag.text = tag_text()
	_tag.modulate = tag_colour()
