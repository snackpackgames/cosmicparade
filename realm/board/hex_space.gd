@tool
class_name HexSpace
extends StaticBody3D
## A single hex space: two authored faces standing from its own top face down to the board base.
##
## Authored as `hex_space.tscn`, so the three children and the `realm_space` layer are in the
## scene tree where the inspector can show them, rather than assembled in `configure`.
## https://github.com/snackpackgames/cosmicparade/issues/148
##
## **The geometry is art, not code.** `Lid` and `Riser` carry meshes baked from
## `assets/realm/hex_prism_source.tscn` by `scripts/bake-meshes.sh`. A hex used to write its own
## 54 vertices through two `SurfaceTool`s, which meant reshaping it took GDScript and getting
## the winding right by hand -- and it was wrong for months without a test noticing (#150).
## https://github.com/snackpackgames/cosmicparade/issues/165
##
## **A hex's height is a transform.** Both faces sit at this body's origin, so one move on the
## body carries the lid, the riser and the collision prism together, and `Riser.scale.y` is the
## only other thing the runtime touches. Nothing authored encodes a height, so the rule that a
## hex's height follows the influence on it (`adr/0014`) is untouched by the art.
##
## `@tool` so `RealmBoard`'s editor preview can build these
## (https://github.com/snackpackgames/cosmicparade/issues/146). It is load-bearing: the three
## `@onready` references below are only assigned if the editor runs `_ready`.
##
## Opening this scene on its own draws a flat hex, so there is something to look at.

const BASE_Y := -2.0
## How tall the authored riser is, so its scale is a ratio and not a bare length. A nominal unit
## on purpose: making it 2.0 to give depth 0 a scale of exactly 1 would put the board's base
## thickness into a committed mesh, which is the same kind of silent second source of truth that
## `HexCoordinates.CIRCUMRADIUS` exists to avoid for hex size.
const RISER_HEIGHT := 1.0

## How long a ground cover takes to grow in or fade out, interruptibly.
## https://github.com/snackpackgames/cosmicparade/issues/191
const COVER_TRANSITION := 0.2
## `biome_ground`, layer 9: an interior hex adds it to its own body, so there is no second body
## (`adr/0008`). https://github.com/snackpackgames/cosmicparade/issues/187
const BIOME_GROUND_LAYER := 256

var hex: Vector2i

var _top_height := 0.0
var _depth := 0
var _lid_material: Material
var _riser_material: Material
var _cover_material: Material
var _refused_before_save := false
var _cover_effect: InfluenceEffect
var _cover_tween: Tween

@onready var _lid: MeshInstance3D = %Lid
@onready var _ground_cover: MeshInstance3D = %GroundCover
@onready var _riser: MeshInstance3D = %Riser
@onready var _collision_shape: CollisionShape3D = %CollisionShape3D
@onready var _refusal_mark: MeshInstance3D = %RefusalMark


## Draws a flat hex, in the board's materials, when `hex_space.tscn` is itself the scene being
## edited. A hex on a board is never the edited scene -- `realm.tscn` is -- so the board stays
## the only thing that configures its own spaces.
## https://github.com/snackpackgames/cosmicparade/issues/148
func _ready() -> void:
	if Engine.is_editor_hint() and get_tree().edited_scene_root == self:
		configure(Vector2i.ZERO, BoardMaterial.create_lid(), BoardMaterial.create_riser(),
				Vector2i.ZERO)
		set_depth(0)


## Keeps generated state out of any scene file that holds this node. Godot sends these two
## notifications around an editor save for this purpose.
func _notification(what: int) -> void:
	if not Engine.is_editor_hint():
		return
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		_clear_generated_state()
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_restore_generated_state()


## Dressed per node rather than with a `material_override` on one mesh: a weathered lid and a
## cut riser are two different materials, and two nodes say so in the scene tree where a single
## mesh's surface indices could only say it in code.
## https://github.com/snackpackgames/cosmicparade/issues/165
##
## **x and z are measured from `frame`, y is not.** A wing groups its spaces under one node, so a
## space sits at its offset from the wing's anchor and the wing carries it the rest of the way;
## `Vector2i.ZERO` is the identity, a space with no frame. Height follows the influence on a hex
## (`adr/0014`), not its wing, so `set_depth` stays absolute. `hex` stays the board coordinate
## whatever the frame: `HexCursor` reads it off the collider, and a wing-local offset there would
## be the second coordinate space `adr/0015` forbids.
func configure(space_hex: Vector2i, lid: Material, riser: Material, frame: Vector2i,
		cover: Material = null) -> void:
	hex = space_hex
	var offset := HexCoordinates.center_of(space_hex) - HexCoordinates.center_of(frame)
	position.x = offset.x
	position.z = offset.z
	_lid_material = lid
	_riser_material = riser
	_lid.material_override = lid
	_riser.material_override = riser
	_cover_material = cover
	_ground_cover.material_override = cover


## Both of the two numbers a depth decides. The body rises to the hex's top face, carrying both
## faces and the prism with it, and the wall stretches to reach `BASE_Y` from there.
func set_depth(depth: int) -> void:
	_depth = depth
	_top_height = Elevation.height_for_depth(depth)
	position.y = _top_height
	_riser.scale.y = (_top_height - BASE_Y) / RISER_HEIGHT
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	# Built in the body's own space, and the body stands at the hex's top face, so the top ring
	# is at local zero and the base is however far `BASE_Y` is from there.
	for offset in HexCoordinates.corner_offsets():
		points.append(offset)
		points.append(offset + Vector3(0.0, BASE_Y - _top_height, 0.0))
	shape.points = points
	_collision_shape.shape = shape


## What this hex's influence looks like, as per-hex values on the board's shared materials: the
## effect's colour, how strongly it reads (`0.0` is none), and whether the hex is at its ceiling.
## Instance uniforms rather than a material per hex, so the board still shares one lid material
## and one riser material. https://github.com/snackpackgames/cosmicparade/issues/184
func show_influence(color: Color, strength: float, at_ceiling: bool) -> void:
	for face: MeshInstance3D in [_lid, _riser, _ground_cover]:
		face.set_instance_shader_parameter("influence_color", color)
		face.set_instance_shader_parameter("influence_strength", strength)
		face.set_instance_shader_parameter("at_ceiling", 1.0 if at_ceiling else 0.0)


## Grows the ground cover of `effect` over this hex's lid, or fades it out for null or an effect
## with no cover colours. The `biome_ground` bit follows at once, so physics never lags the
## look. A change mid-transition reverses from the scale it has reached. Always shown, whatever
## the reading layers (#186). https://github.com/snackpackgames/cosmicparade/issues/191
func set_cover(effect: InfluenceEffect) -> void:
	var wanted := effect if effect != null and effect.cover_colors.size() >= 2 else null
	if wanted == _cover_effect:
		return
	_cover_effect = wanted
	if _cover_tween != null:
		_cover_tween.kill()
	if wanted == null:
		collision_layer &= ~BIOME_GROUND_LAYER
		_tween_cover_to(0.0)
		_cover_tween.finished.connect(_hide_cover_if_cleared)
		return
	_ground_cover.set_instance_shader_parameter("cover_a", wanted.cover_colors[0])
	_ground_cover.set_instance_shader_parameter("cover_b", wanted.cover_colors[1])
	collision_layer |= BIOME_GROUND_LAYER
	_ground_cover.visible = true
	_tween_cover_to(1.0)


## True from the moment a cover is set until it is cleared, mid-transition included.
func has_cover() -> bool:
	return _cover_effect != null


## Parents a node under this space, so it rides the hex's frame and height.
func attach(node: Node3D) -> void:
	add_child(node)


func _tween_cover_to(target: float) -> void:
	var span := absf(target - _ground_cover.scale.x)
	_cover_tween = create_tween()
	_cover_tween.tween_property(_ground_cover, "scale", Vector3(target, 1.0, target),
			COVER_TRANSITION * span)


func _hide_cover_if_cleared() -> void:
	if _cover_effect == null:
		_ground_cover.visible = false


func top_height() -> float:
	return _top_height


## PLACEHOLDER GEOMETRY. A flat slab on this hex's own top face, shown while a refused target
## fails on this hex. The hex draws its own mark, so no other node reaches over it. The mark
## carries no collision, so it never shadows the cursor's ray. How a refusal looks is art
## direction. https://github.com/snackpackgames/cosmicparade/issues/62
func show_refusal(refused: bool) -> void:
	_refusal_mark.visible = refused


func is_refused() -> bool:
	return _refusal_mark.visible


## Drops everything this node generates, so a scene save writes the empty body the `.tscn`
## declares rather than a snapshot of one depth.
##
## The two meshes are deliberately left alone. They are authored resources now, and wiping them
## would write an empty body over the art -- the opposite of the bug this guards against.
func _clear_generated_state() -> void:
	_lid.material_override = null
	_riser.material_override = null
	_ground_cover.material_override = null
	_collision_shape.shape = null
	position.y = 0.0
	_riser.scale.y = 1.0
	# Runtime state: a save must not write a refusal that happened to be showing.
	_refused_before_save = _refusal_mark.visible
	_refusal_mark.visible = false


## Puts back what `_clear_generated_state` dropped, at the depth this space already had, so the
## viewport looks the same after a save as before it.
func _restore_generated_state() -> void:
	_lid.material_override = _lid_material
	_riser.material_override = _riser_material
	_ground_cover.material_override = _cover_material
	set_depth(_depth)
	_refusal_mark.visible = _refused_before_save
