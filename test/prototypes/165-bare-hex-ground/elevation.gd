class_name Elevation
extends RefCounted
## The elevation rule: height from depth.
##
## SNAPSHOT EDIT: the game's `realm/elevation.gd` also derives a hex's depth from the influence
## zones covering it, through `InfluenceZone` and `Domain`. This prototype sets depth by hand to
## build a stepped plateau, so those four functions and the two classes behind them are left
## out. `height_for_depth` is the whole of what `hex_space.gd` reads.

const MAX_DEPTH := 4
const STEP_RATIO := 0.35


static func height_for_depth(depth: int) -> float:
	return depth * STEP_RATIO * HexCoordinates.CIRCUMRADIUS
