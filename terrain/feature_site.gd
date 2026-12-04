class_name FeatureSite
extends RefCounted
## Where one feature stands: a seam, the side it faces out of, and the drop it spans.

## The two hexes' coordinates, the lexicographically smaller hex first.
var key: Vector4i
var facing: Vector2i
var toward: Vector2i
var feature: TerrainFeature
## `depth(facing) - depth(toward)`, or `depth(facing)` when `toward` is off the board.
var drop := 0
