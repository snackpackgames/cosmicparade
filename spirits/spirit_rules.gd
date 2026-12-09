class_name SpiritRules
extends GameData
## The placeholder numbers that govern spirits: the bond ladder, gift values, summons and the
## starting stock.

const DEFAULT_PATH := "res://data/spirits/spirit_rules/default.tres"
const ROMAN := ["", "I", "II", "III", "IV", "V"]

@export var tier_thresholds: Array[int] = [0, 100, 300]
@export var neutral_points: int = 10
@export var liked_points: int = 25
@export var loved_points: int = 50
@export var summon_parades: int = 3
@export var visitor_boon_reach: int = 1
@export var summon_boon_reach: int = 2
@export var starting_fruit: int = 4
@export var starting_gifts: int = 5
@export var starting_arrangements: int = 2


func tier_for(points: int) -> int:
	var tier := 0
	for threshold in tier_thresholds:
		if threshold <= points:
			tier += 1
	return tier


func highest_tier() -> int:
	return tier_thresholds.size()


func progress(points: int) -> float:
	var tier := tier_for(points)
	if tier >= highest_tier():
		return 1.0
	var floor_points := tier_thresholds[tier - 1]
	var ceiling_points := tier_thresholds[tier]
	return float(points - floor_points) / float(ceiling_points - floor_points)
