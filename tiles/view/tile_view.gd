class_name TileView
extends Node3D
## Draws a fired Tile as a glazed hex slab lying flat, front up (adr/0019). It builds its own
## meshes and materials; nothing here evaluates rules.

const SHADER := preload("res://tiles/view/tile.gdshader")
const CIRCUMRADIUS := 0.46
const THICKNESS := 0.3
const TOP := 0
const BOTTOM := 1
const SIDES := 2

var _face_up := true
var _materials: Array[ShaderMaterial] = []

@onready var _top: MeshInstance3D = $Top
@onready var _bottom: MeshInstance3D = $Bottom
@onready var _sides: MeshInstance3D = $Sides


func _ready() -> void:
	_top.mesh = _cap_mesh(1.0)
	_bottom.mesh = _cap_mesh(-1.0)
	_sides.mesh = _sides_mesh()
	var parts: Array[MeshInstance3D] = [_top, _bottom, _sides]
	for part in parts.size():
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("part", part)
		parts[part].material_override = material
		_materials.append(material)


func show_tile(tile: Tile, owner_mark: StringName = &"star") -> void:
	var clay := tile.clay
	var glaze_colour := tile.variant().colour
	var domains := clay.domains
	var domain_a := TileColours.domain(domains[0])
	var domain_b := TileColours.domain(domains[-1])
	var marbled := clay.marble_colour.a > 0.0
	var wash_offset := float(absi(hash(clay.resource_path)) % 1000) / 1000.0
	var front_effect := TileGlyphs.texture(tile.front_effect().glyph_name())
	var front_trigger := TileGlyphs.texture(tile.front_trigger().glyph_name())
	var back_effect := TileGlyphs.texture(tile.back_effect().glyph_name())
	var back_trigger := TileGlyphs.texture(tile.back_trigger().glyph_name())
	for part in _materials.size():
		var material := _materials[part]
		material.set_shader_parameter("glaze_colour", glaze_colour)
		material.set_shader_parameter("clay_colour", clay.body_colour)
		material.set_shader_parameter(
			"clay_colour_b", clay.marble_colour if marbled else clay.body_colour
		)
		material.set_shader_parameter("domain_a", domain_a)
		material.set_shader_parameter("domain_b", domain_b)
		material.set_shader_parameter("two_domain", domains.size() > 1)
		material.set_shader_parameter("wash_offset", wash_offset)
		material.set_shader_parameter("lustred", part == TOP and tile.lustre != null)
		material.set_shader_parameter("glyph_lustre", TileGlyphs.texture(&"lustre"))
		material.set_shader_parameter("backstamp", TileGlyphs.texture(owner_mark))
		var on_back := part == BOTTOM
		material.set_shader_parameter("glyph_effect", back_effect if on_back else front_effect)
		material.set_shader_parameter("glyph_trigger", back_trigger if on_back else front_trigger)


func set_face_up(front: bool) -> void:
	_face_up = front
	rotation = Vector3(0.0 if front else PI, 0.0, 0.0)


func is_face_up() -> bool:
	return _face_up


func material_for(part: int) -> ShaderMaterial:
	return _materials[part]


func _corners() -> Array[Vector3]:
	var corners: Array[Vector3] = []
	for index in 6:
		var angle := TAU * index / 6.0
		corners.append(Vector3(cos(angle), 0.0, sin(angle)) * CIRCUMRADIUS)
	return corners


## A hex cap facing `face` (+1 up, -1 down). UVs run across the hex; the bottom's v is
## mirrored so it reads the right way round once the tile is turned over.
func _cap_mesh(face: float) -> ArrayMesh:
	var corners := _corners()
	var mesh := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3(0.0, face, 0.0))
	for index in 6:
		var points: Array[Vector3] = [Vector3.ZERO, corners[index], corners[(index + 1) % 6]]
		# The bottom cap is wound the other way, so it is front-facing seen from below. Wound like
		# the top, it is a back face there, and with culling off Godot flips a back face's normal
		# away from the light: a face-down tile rendered black.
		if face < 0.0:
			points.reverse()
		for point in points:
			var u := point.x / (2.0 * CIRCUMRADIUS) + 0.5
			var v := point.z / (2.0 * CIRCUMRADIUS) + 0.5
			tool.set_uv(Vector2(u, v if face > 0.0 else 1.0 - v))
			tool.add_vertex(point + Vector3(0.0, THICKNESS / 2.0 * face, 0.0))
	tool.commit(mesh)
	return mesh


func _sides_mesh() -> ArrayMesh:
	var corners := _corners()
	var half := Vector3(0.0, THICKNESS / 2.0, 0.0)
	var mesh := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in 6:
		var start := corners[index]
		var end := corners[(index + 1) % 6]
		var normal := ((start + end) / 2.0).normalized()
		var u_start := index / 6.0
		var u_end := (index + 1) / 6.0
		var quad: Array = [
			[start + half, Vector2(u_start, 0.0)],
			[end + half, Vector2(u_end, 0.0)],
			[end - half, Vector2(u_end, 1.0)],
			[start - half, Vector2(u_start, 1.0)],
		]
		for corner_index: int in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(normal)
			tool.set_uv(quad[corner_index][1])
			tool.add_vertex(quad[corner_index][0])
	tool.commit(mesh)
	return mesh
