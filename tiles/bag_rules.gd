class_name BagRules
extends GameData
## The size and copy limits every bag obeys.

const DEFAULT_PATH := "res://data/tiles/bag_rules/default.tres"

@export var min_size: int = 12
@export var max_size: int = 20
@export var copy_cap: int = 3
@export var shortlist: int = 3
