extends Node3D
## PROTOTYPE (#222) -- throwaway. One tile: a hex prism lying flat, glazed front up, clay back
## down (#215). Its mesh has three surfaces (top, bottom, sides), each with the same shader and
## a different `part`. `style` picks the variant's thickness and how slots are shown.

const Data := preload("res://data.gd")
const SHADER := preload("res://tile.gdshader")
const CIRCUMRADIUS := 0.46
const THICKNESS := [0.3, 0.1, 0.2, 0.3]

var config := {}
var style := 0
var flipped := false
var body: MeshInstance3D


func configure(new_config: Dictionary, new_style: int) -> void:
	config = new_config
	style = new_style
	flipped = config.get("flipped", false)
	if body:
		body.queue_free()
	body = MeshInstance3D.new()
	body.mesh = _mesh(THICKNESS[style])
	for part in 3:
		body.set_surface_override_material(part, _material(part))
	add_child(body)
	rotation.x = PI if flipped else 0.0


func thickness() -> float:
	return THICKNESS[style]


func flip() -> void:
	flipped = not flipped
	config["flipped"] = flipped
	var rest := position
	var tween := create_tween()
	tween.tween_property(self, "position", rest + Vector3(0, 0.7, 0), 0.25) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "rotation:x", PI if flipped else 0.0, 0.4) \
			.set_trans(Tween.TRANS_BACK)
	tween.tween_property(self, "position", rest, 0.25) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _material(part: int) -> ShaderMaterial:
	var clay: Dictionary = Data.CLAYS[config["clay"]]
	var variant: Dictionary = Data.GLAZES[config["glaze"]][config["atmosphere"]]
	var domains: Array = clay["domains"]
	var domain_a: Color = Data.DOMAIN_COLOURS[domains[0]]
	var domain_b: Color = Data.DOMAIN_COLOURS[domains[-1]]
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("part", part)
	material.set_shader_parameter("style", style)
	material.set_shader_parameter("glaze_colour", variant["colour"])
	var earth: Color = clay["earth"]
	material.set_shader_parameter("clay_colour", earth.lerp(domain_a, 0.3))
	material.set_shader_parameter("clay_colour_b", earth.lerp(domain_b, 0.45))
	material.set_shader_parameter("domain_a", domain_a)
	material.set_shader_parameter("domain_b", domain_b)
	material.set_shader_parameter("two_domain", domains.size() > 1)
	material.set_shader_parameter("lustred", config["lustred"])
	material.set_shader_parameter("wash_offset", float(config["clay"].hash() % 7) * 0.5)
	material.set_shader_parameter("glyph_lustre", Data.glyph(Data.LUSTRE["glyph"]))
	material.set_shader_parameter("backstamp", Data.glyph(config["owner"]))
	if part == 1:
		material.set_shader_parameter("glyph_effect", Data.glyph(clay["effect_glyph"]))
		material.set_shader_parameter("glyph_trigger", Data.glyph(clay["trigger_glyph"]))
	else:
		material.set_shader_parameter("glyph_effect", Data.glyph(variant["effect_glyph"]))
		material.set_shader_parameter("glyph_trigger", Data.glyph(variant["trigger_glyph"]))
	return material


## A hex prism centred on the origin, corners on the x axis. Top and bottom UVs run across the
## hex; the bottom's v is mirrored so it reads the right way round once the tile is flipped.
func _mesh(height: float) -> ArrayMesh:
	var corners: Array[Vector3] = []
	for index in 6:
		var angle := TAU * index / 6.0
		corners.append(Vector3(cos(angle), 0, sin(angle)) * CIRCUMRADIUS)
	var top := height / 2.0
	var mesh := ArrayMesh.new()
	var tool := SurfaceTool.new()
	for face in [1.0, -1.0]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_normal(Vector3(0, face, 0))
		for index in 6:
			var a := corners[index]
			var b := corners[(index + 1) % 6]
			for point: Vector3 in [Vector3.ZERO, a, b]:
				var u := point.x / (2.0 * CIRCUMRADIUS) + 0.5
				var v := point.z / (2.0 * CIRCUMRADIUS) + 0.5
				if face < 0:
					v = 1.0 - v
				tool.set_uv(Vector2(u, v))
				tool.add_vertex(point + Vector3(0, top * face, 0))
		tool.commit(mesh)
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in 6:
		var a := corners[index]
		var b := corners[(index + 1) % 6]
		var normal := ((a + b) / 2.0).normalized()
		var u0 := index / 6.0
		var u1 := (index + 1) / 6.0
		var quad := [
			[a + Vector3(0, top, 0), Vector2(u0, 0)],
			[b + Vector3(0, top, 0), Vector2(u1, 0)],
			[b - Vector3(0, top, 0), Vector2(u1, 1)],
			[a - Vector3(0, top, 0), Vector2(u0, 1)],
		]
		for corner_index: int in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(normal)
			tool.set_uv(quad[corner_index][1])
			tool.add_vertex(quad[corner_index][0])
	tool.commit(mesh)
	return mesh
