extends RefCounted
## PROTOTYPE (#357, copied from #346) -- throwaway. Parade-ground tilings, each as a flat list of
## spaces on the XZ plane (x, z carried as a Vector2). A space is a Dictionary:
##   kind   -- "hex", "octagon", "square" or "triangle"
##   main   -- true for the large spaces a tile is meant to stand on
##   centre -- Vector2
##   points -- PackedVector2Array, the polygon's corners in order
## Every tiling is clipped to a disc of `radius` world units by space centre. Sizes are chosen so a
## main space has roughly the realm hex's area (circumradius 1, `common/hex_coordinates.gd`).

const SQRT3 := 1.7320508
const SQRT2 := 1.4142136


## A: plain flat-top hexes, laid out exactly as the realm lays them out.
static func hexes(radius: float) -> Array:
	var spaces := []
	var reach := int(ceil(radius)) + 2
	for q in range(-reach, reach + 1):
		for r in range(-reach, reach + 1):
			var centre := Vector2(1.5 * q, SQRT3 * (r + q * 0.5))
			if centre.length() <= radius:
				spaces.append(_space("hex", true, _regular(centre, 6, 1.0, 0.0)))
	return spaces


## B: the truncated square tiling (4.8.8): octagons on a square grid, a small diamond in each gap.
## The README's own example ("a repeating octagon-and-diamond combination").
static func octagons(radius: float) -> Array:
	var spaces := []
	# An octagon with the realm hex's area (2.598) has edge sqrt(2.598 / (2 * (1 + sqrt2))).
	var edge := sqrt(2.598 / (2.0 * (1.0 + SQRT2)))
	var pitch := edge * (1.0 + SQRT2)
	var circum := edge / (2.0 * sin(PI / 8.0))
	var reach := int(ceil(radius / pitch)) + 2
	for i in range(-reach, reach + 1):
		for j in range(-reach, reach + 1):
			var centre := Vector2(i, j) * pitch
			if centre.length() <= radius:
				spaces.append(_space("octagon", true, _regular(centre, 8, circum, PI / 8.0)))
			var gap := centre + Vector2(pitch, pitch) * 0.5
			if gap.length() <= radius:
				spaces.append(_space("square", false, _regular(gap, 4, edge / SQRT2, 0.0)))
	return spaces


## C: the rhombitrihexagonal tiling (3.4.6.4): the realm's hexes pushed apart, a square on every
## edge between two of them and a triangle where three meet. Hexes never touch each other here.
static func hexes_and_squares(radius: float) -> Array:
	var spaces := []
	var edge := 1.0
	var pitch := edge * (1.0 + SQRT3)
	# Lattice directions point at a flat-top hex's edges: 30 + 60k degrees.
	var axis_a := Vector2.from_angle(deg_to_rad(30.0)) * pitch
	var axis_b := Vector2.from_angle(deg_to_rad(90.0)) * pitch
	var reach := int(ceil(radius / pitch)) + 3
	var seen := {}
	for i in range(-reach, reach + 1):
		for j in range(-reach, reach + 1):
			var centre := axis_a * i + axis_b * j
			if centre.length() <= radius:
				spaces.append(_space("hex", true, _regular(centre, 6, edge, 0.0)))
			for k in 3:
				var direction := Vector2.from_angle(deg_to_rad(30.0 + 60.0 * k))
				var middle := centre + direction * pitch * 0.5
				if middle.length() <= radius:
					var key := _key(middle)
					if not seen.has(key):
						seen[key] = true
						spaces.append(_space("square", false, _square(middle, direction, edge)))
			for pair in [[axis_a, axis_b], [axis_b, axis_b - axis_a]]:
				var others: Array = [centre + pair[0], centre + pair[1]]
				var middle: Vector2 = (centre + others[0] + others[1]) / 3.0
				if middle.length() <= radius:
					var key := _key(middle)
					if not seen.has(key):
						seen[key] = true
						var corners := PackedVector2Array()
						for hex_centre in [centre, others[0], others[1]]:
							corners.append(middle + (hex_centre - middle).normalized() * edge / SQRT3)
						spaces.append(_space("triangle", false, corners))
	return spaces


static func _space(kind: String, main: bool, points: PackedVector2Array) -> Dictionary:
	var centre := Vector2.ZERO
	for point in points:
		centre += point
	return {"kind": kind, "main": main, "centre": centre / points.size(), "points": points}


static func _regular(
		centre: Vector2, sides: int, circum: float, offset: float
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in sides:
		points.append(centre + Vector2.from_angle(offset + TAU * k / sides) * circum)
	return points


static func _square(middle: Vector2, direction: Vector2, edge: float) -> PackedVector2Array:
	var along := direction * edge * 0.5
	var across := direction.orthogonal() * edge * 0.5
	return PackedVector2Array([
		middle + along + across, middle - along + across,
		middle - along - across, middle + along - across,
	])


static func _key(point: Vector2) -> Vector2i:
	return Vector2i(roundi(point.x * 100.0), roundi(point.y * 100.0))
