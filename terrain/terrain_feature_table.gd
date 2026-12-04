class_name TerrainFeatureTable
extends GameData
## Every terrain feature the board can grow. Order is the tie-break when several qualify for a
## seam, so reordering is a gameplay change.

const BOARD_PATH := "res://data/terrain/feature_table/board.tres"

@export var features: Array[TerrainFeature] = []
