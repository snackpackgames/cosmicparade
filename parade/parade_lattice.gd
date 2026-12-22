class_name ParadeLattice
extends RefCounted
## The parade ground's geometry: the realm's hex lattice pulled apart so a unit square fits between
## every pair of neighbours and a unit triangle where three meet (#346).
## https://github.com/snackpackgames/cosmicparade/issues/346

## (1 + √3) / √3: neighbouring centres move from √3 to 1 + √3 apart, leaving a gap of exactly 1.
const SPREAD := 1.5773502691896257


## Hex order: ascending x (q), then ascending y (r).
static func in_order(hexes: Array[Vector2i]) -> Array[Vector2i]:
	var result := hexes.duplicate()
	result.sort_custom(_hex_before)
	return result


static func hexes(radius: int) -> Array[Vector2i]:
	return in_order(HexCoordinates.disc(Vector2i.ZERO, radius))


## Every square and triangle whose hexes all lie in `hexes`: squares first, each kind ordered by
## its hexes.
static func shapes(hexes: Array[Vector2i]) -> Array[ParadeShape]:
	var present: Dictionary[Vector2i, bool] = {}
	for hex in hexes:
		present[hex] = true
	var squares: Array[ParadeShape] = []
	var triangles: Array[ParadeShape] = []
	for hex in in_order(hexes):
		# Each shape is found once, from its first hex in hex order.
		for i in HexCoordinates.DIRECTIONS.size():
			var next := hex + HexCoordinates.DIRECTIONS[i]
			var turned := hex + HexCoordinates.DIRECTIONS[(i + 1) % HexCoordinates.DIRECTIONS.size()]
			if present.has(next) and _hex_before(hex, next):
				squares.append(ParadeShape.create([hex, next] as Array[Vector2i]))
			if (
				present.has(next)
				and present.has(turned)
				and _hex_before(hex, next)
				and _hex_before(hex, turned)
			):
				triangles.append(ParadeShape.create([hex, next, turned] as Array[Vector2i]))
	squares.sort_custom(_shape_before)
	triangles.sort_custom(_shape_before)
	var result: Array[ParadeShape] = []
	result.append_array(squares)
	result.append_array(triangles)
	return result


static func center_of(hex: Vector2i) -> Vector3:
	return HexCoordinates.center_of(hex) * SPREAD


## The shape's corners, in angular order round its centre: the corners of its hexes nearest that
## centre, two per hex for a square and one per hex for a triangle.
static func corners_of(shape: ParadeShape) -> PackedVector3Array:
	var middle := Vector3.ZERO
	for hex in shape.hexes:
		middle += center_of(hex)
	middle /= shape.hexes.size()
	var per_hex := 1 if shape.is_triangle() else 2
	var corners: Array[Vector3] = []
	for hex in shape.hexes:
		var own: Array[Vector3] = []
		for offset in HexCoordinates.corner_offsets():
			own.append(center_of(hex) + offset)
		own.sort_custom(
			func(a: Vector3, b: Vector3) -> bool:
				return a.distance_squared_to(middle) < b.distance_squared_to(middle)
		)
		corners.append_array(own.slice(0, per_hex))
	corners.sort_custom(
		func(a: Vector3, b: Vector3) -> bool:
			return atan2(a.z - middle.z, a.x - middle.x) < atan2(b.z - middle.z, b.x - middle.x)
	)
	return PackedVector3Array(corners)


static func _hex_before(a: Vector2i, b: Vector2i) -> bool:
	return a.x < b.x or (a.x == b.x and a.y < b.y)


static func _shape_before(a: ParadeShape, b: ParadeShape) -> bool:
	for i in a.hexes.size():
		if a.hexes[i] != b.hexes[i]:
			return _hex_before(a.hexes[i], b.hexes[i])
	return false
