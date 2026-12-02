class_name InfluenceProjector
extends Node3D
## Projects a thing's influence over the hexes it occupies, and draws the part of it that falls
## past the board's edge. The spec is read once, in `configure`.
## https://github.com/snackpackgames/cosmicparade/issues/127
## https://github.com/snackpackgames/cosmicparade/issues/59
## https://github.com/snackpackgames/cosmicparade/issues/62
##
## PLACEHOLDER GEOMETRY for the spill: the coordinates of the zone with no hex under them. A rim
## placement is legal and merely weaker, so this is deliberately a different shape from the
## refusal's marks. Meshes carry no collision. How the spill looks is art direction.

const SPILL_COLOR := Color(0.45, 0.7, 1.0, 0.35)
const SPILL_RADIUS := 0.5
const SPILL_HEIGHT := 0.25

var _domain: Domain.Kind = Domain.Kind.FOREST
var _reach := 1
var _vessel: Vessel
var _from_vessel := false
var _spill: Dictionary = {}
var _mesh: CylinderMesh
var _material: StandardMaterial3D


## `vessel` is null unless `spec.from_vessel`.
func configure(spec: InfluenceProjectionSpec, vessel: Vessel) -> void:
	_domain = spec.domain
	_reach = spec.reach
	_from_vessel = spec.from_vessel
	_vessel = vessel if spec.from_vessel else null


## Null when projecting from an empty vessel, never an empty zone: the depth tally counts zones,
## so an empty entry would be miscounted as coverage.
## https://github.com/snackpackgames/cosmicparade/issues/37
func zone_over(hexes: Array[Vector2i]) -> InfluenceZone:
	if not _from_vessel:
		return InfluenceZone.project(_domain, hexes, _reach)
	if _vessel == null or not _vessel.holds_offering():
		return null
	return InfluenceZone.project(_vessel.offering.domain, hexes, _reach)


func show_spill(hexes: Array[Vector2i], geometry: RealmGeometry) -> void:
	clear_spill()
	var zone := zone_over(hexes)
	if zone == null:
		return
	for coordinate in zone.coordinates():
		if geometry.has_hex(coordinate):
			continue
		var instance := MeshInstance3D.new()
		instance.mesh = _post()
		instance.material_override = _tint()
		instance.top_level = true
		add_child(instance)
		var position := HexCoordinates.center_of(coordinate)
		position.y = SPILL_HEIGHT * 0.5
		instance.position = position
		_spill[coordinate] = instance


func clear_spill() -> void:
	for instance: MeshInstance3D in _spill.values():
		remove_child(instance)
		instance.queue_free()
	_spill.clear()


func spilled_hexes() -> Array[Vector2i]:
	var hexes: Array[Vector2i] = []
	hexes.assign(_spill.keys())
	return hexes


func _post() -> CylinderMesh:
	if _mesh == null:
		_mesh = CylinderMesh.new()
		_mesh.radial_segments = 12
		_mesh.rings = 1
		_mesh.top_radius = 0.0
		_mesh.bottom_radius = SPILL_RADIUS
		_mesh.height = SPILL_HEIGHT
	return _mesh


func _tint() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = SPILL_COLOR
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _material
