class_name ParadeSpace
extends StaticBody3D
## One hex of the parade ground: a flat slab the pointer picks on `parade_space`, showing its
## blight, the blight's next step, a blessing, the carry preview and a refusal (#357). Placeholder
## look, from the #357 prototype.
## https://github.com/snackpackgames/cosmicparade/issues/357

## Every space's top, so tiles and shapes sit flush.
const TOP := 0.2
## The slab is drawn a little inside its hex, so seams show between spaces.
const INSET := 0.93
const CLEAN := Color("8a8478")
const BLIGHT := Color("1c1a12")
const BLIGHT_GLOW := Color("3a4a10")
const NEXT_TINT := Color("b04020")
const NEXT_AMOUNT := 0.55
const PREVIEW_AMOUNT := 0.45
const REFUSED_TINT := Color(1.0, 0.35, 0.35)
const REFUSED_AMOUNT := 0.5
const BLESSING_COLOUR := Color("f0c040")

var hex := Vector2i.ZERO
var blighted := false
var next := false
var blessed := false
var previewed := false
var refused := false

var _material := StandardMaterial3D.new()

@onready var _slab: MeshInstance3D = $Slab
@onready var _blessing: MeshInstance3D = $Blessing
@onready var _collision_shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	collision_layer = 1 << 24
	collision_mask = 0
	var corners := HexCoordinates.corner_offsets()
	_slab.mesh = SlabMesh.of(SlabMesh.inset(corners, INSET), TOP)
	_material.roughness = 0.8
	_slab.material_override = _material
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for corner in corners:
		points.append(corner)
		points.append(corner + Vector3(0.0, TOP, 0.0))
	shape.points = points
	_collision_shape.shape = shape
	_blessing.mesh = SlabMesh.of(_star(), 0.06)
	_blessing.position.y = TOP
	var gold := StandardMaterial3D.new()
	gold.albedo_color = BLESSING_COLOUR
	gold.emission_enabled = true
	gold.emission = BLESSING_COLOUR * 0.4
	_blessing.material_override = gold
	_paint()


func show_state(
	is_blighted: bool, is_next: bool, is_blessed: bool, is_previewed: bool, is_refused: bool
) -> void:
	blighted = is_blighted
	next = is_next
	blessed = is_blessed
	previewed = is_previewed
	refused = is_refused
	_paint()


func _paint() -> void:
	if not is_node_ready():
		return
	var colour := BLIGHT if blighted else CLEAN
	var glow := BLIGHT_GLOW if blighted else Color.BLACK
	if next:
		colour = colour.lerp(NEXT_TINT, NEXT_AMOUNT)
	if previewed:
		colour = colour.lerp(Color.WHITE, PREVIEW_AMOUNT)
	if refused:
		colour = colour.lerp(REFUSED_TINT, REFUSED_AMOUNT)
	_material.albedo_color = colour
	_material.emission_enabled = glow != Color.BLACK
	_material.emission = glow
	_blessing.visible = blessed


# A five-pointed star, in ascending angle so it winds like a hex.
static func _star() -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in 10:
		var angle := TAU * i / 10.0
		var reach := 0.4 if i % 2 == 0 else 0.17
		ring.append(Vector3(cos(angle), 0.0, sin(angle)) * reach)
	return ring
