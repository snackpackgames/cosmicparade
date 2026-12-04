class_name SeamContext
extends RefCounted
## One side's view of a seam between a region hex and the hex across it. The outside is the void
## when it is off the board: no coverage and no depth.

var inside: Vector2i
var outside: Vector2i
var outside_on_board := false
var inside_counts: Dictionary = {}
var outside_counts: Dictionary = {}
var inside_depth := 0
var outside_depth := 0
var region_interior_size := 0
