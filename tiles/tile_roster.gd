class_name TileRoster
extends GameData
## The authored set of clays, glazes, fuels and lustres, and the stock a new realm starts with.

const PLACEHOLDER_PATH := "res://data/tiles/tile_roster/placeholder.tres"

@export var clays: Array[Clay] = []
@export var glazes: Array[Glaze] = []
@export var fuels: Array[Fuel] = []
@export var lustre_list: LustreList
@export var starting_clay: int = 8
@export var starting_glaze: int = 8
@export var starting_fuel: int = 12
@export var starting_bond_tier: int = 1
