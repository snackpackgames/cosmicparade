@tool
class_name HexSpace
extends StaticBody3D
## A single hex space: a prism from its own top face down to the board base.
##
## Authored as `hex_space.tscn`, so the two children and the `realm_space` layer are in the
## scene tree where the inspector can show them, rather than assembled in `configure`. What
## stays in code is what is derived: the extent the board draws (`adr/0015`) and this prism's
## height, which follows the influence on the hex (`adr/0014`).
## https://github.com/snackpackgames/cosmicparade/issues/148
##
## `@tool` so `RealmBoard`'s editor preview can build these
## (https://github.com/snackpackgames/cosmicparade/issues/146). It is load-bearing now rather
## than inert: the two `@onready` references below are only assigned if the editor runs `_ready`,
## and without them a previewed space would reach for a null mesh.
##
## Opening this scene on its own draws a flat hex, so there is something to look at. The mesh,
## the shape and the material are all generated, so none of them may reach the `.tscn`: a hex's
## height is derived from the influence on it (`adr/0014`) and an authored copy could drift from
## what the runtime makes. `_notification` drops them around a save for exactly that reason.

const BASE_Y := -2.0
const UV_SCALE := 0.5

var hex: Vector2i

var _top_height := 0.0
var _depth := 0
var _lid_material: Material
var _riser_material: Material

@onready var _mesh_instance: MeshInstance3D = %MeshInstance3D
@onready var _collision_shape: CollisionShape3D = %CollisionShape3D


## Draws a flat hex, in the board's placeholder material, when `hex_space.tscn` is itself the
## scene being edited. A hex on a board is never the edited scene -- `realm.tscn` is -- so the
## board stays the only thing that configures its own spaces.
## https://github.com/snackpackgames/cosmicparade/issues/148
func _ready() -> void:
	if Engine.is_editor_hint() and get_tree().edited_scene_root == self:
		configure(Vector2i.ZERO, BoardMaterial.create_lid(), BoardMaterial.create_riser())
		set_depth(0)


## Keeps the generated geometry out of any scene file that holds this node. Godot sends these
## two notifications around an editor save for this purpose: the mesh, shape and material go
## away before the file is written and come back after, so the `.tscn` on disk carries the empty
## body it declares and the viewport still shows a hex.
func _notification(what: int) -> void:
	if not Engine.is_editor_hint():
		return
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		_clear_generated_state()
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_restore_generated_state()


## Dressed per surface rather than with a `material_override`, which would cover the whole
## mesh: surface 0 is the lid's fan and surface 1 the walls, and a weathered lid and a cut
## riser are two different materials.
## https://github.com/snackpackgames/cosmicparade/issues/165
func configure(space_hex: Vector2i, lid: Material, riser: Material) -> void:
	hex = space_hex
	position = HexCoordinates.center_of(hex)
	_lid_material = lid
	_riser_material = riser
	_dress()


func set_depth(depth: int) -> void:
	_depth = depth
	_top_height = Elevation.height_for_depth(depth)
	_mesh_instance.mesh = _build_mesh()
	# A surface override is held against a surface index, so rebuilding the mesh drops both.
	_dress()
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for offset in HexCoordinates.corner_offsets():
		points.append(offset + Vector3(0.0, _top_height, 0.0))
		points.append(offset + Vector3(0.0, BASE_Y, 0.0))
	shape.points = points
	_collision_shape.shape = shape


func top_height() -> float:
	return _top_height


## Drops everything this node generates, so a scene save writes the empty body the `.tscn`
## declares rather than a snapshot of one depth.
func _clear_generated_state() -> void:
	# The overrides go first: they are held against surface indices, and a `MeshInstance3D`
	# keeps them when its mesh is taken away rather than dropping them with it.
	for surface in _mesh_instance.get_surface_override_material_count():
		_mesh_instance.set_surface_override_material(surface, null)
	_mesh_instance.mesh = null
	_collision_shape.shape = null


## Puts back what `_clear_generated_state` dropped, at the depth this space already had, so the
## viewport looks the same after a save as before it.
func _restore_generated_state() -> void:
	set_depth(_depth)


## Puts each material on the surface it belongs to. A null mesh has no surfaces to hold them,
## so this does nothing until `set_depth` has built one -- which is also what clears them.
func _dress() -> void:
	if _mesh_instance.mesh == null:
		return
	_mesh_instance.set_surface_override_material(0, _lid_material)
	_mesh_instance.set_surface_override_material(1, _riser_material)


## Two surfaces in one mesh: the lid's fan first, the walls second. `material_override` covers
## a whole mesh and the two faces want different materials -- a lid is the rock weathered and a
## wall is the same rock cut open -- so `configure` dresses them per surface instead.
func _build_mesh() -> ArrayMesh:
	var corners := HexCoordinates.corner_offsets()
	var top := Vector3(0.0, _top_height, 0.0)
	var base := Vector3(0.0, BASE_Y, 0.0)
	# Clockwise, which is what Godot culls against: every triangle below is ordered so its
	# right-hand normal points away from the side the face is seen from, opposite to the
	# shading normal. https://github.com/snackpackgames/cosmicparade/issues/150
	var lid := SurfaceTool.new()
	lid.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		# A fan of one triangle per edge. A flat face wants the fan anyway, and it keeps every
		# lid vertex on either the centre or a corner.
		_add_vertex(lid, top, Vector3.UP)
		_add_vertex(lid, corners[i] + top, Vector3.UP)
		_add_vertex(lid, corners[(i + 1) % 6] + top, Vector3.UP)
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var next := (i + 1) % 6
		var normal := ((corners[i] + corners[next]) * 0.5).normalized()
		_add_vertex(walls, corners[i] + top, normal)
		_add_vertex(walls, corners[next] + base, normal)
		_add_vertex(walls, corners[next] + top, normal)
		_add_vertex(walls, corners[i] + top, normal)
		_add_vertex(walls, corners[i] + base, normal)
		_add_vertex(walls, corners[next] + base, normal)
	return walls.commit(lid.commit())


# UV2.x carries how far this vertex falls below the hex's own top face, which is what lets the
# riser's shader grout the lip of a wall. It cannot be a uniform: one material serves every
# space on the board, so the shader has no way to know how tall this particular hex stands.
# UV2.y is unused -- it carried #165's rim exposure, and the break it fed is gone.
# https://github.com/snackpackgames/cosmicparade/issues/163
func _add_vertex(tool: SurfaceTool, vertex: Vector3, normal: Vector3) -> void:
	var world := vertex + HexCoordinates.center_of(hex)
	tool.set_normal(normal)
	tool.set_uv(Vector2(world.x, world.z) * UV_SCALE)
	tool.set_uv2(Vector2(_top_height - vertex.y, 0.0))
	tool.add_vertex(vertex)
