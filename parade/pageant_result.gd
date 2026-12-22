class_name PageantResult
extends RefCounted
## How a pageant ended and what it rolled (#347, #354).
## https://github.com/snackpackgames/cosmicparade/issues/347

enum Outcome { CLEANSED, ROUND_LIMIT, WITHDREW }

var outcome: Outcome
var score := 0
var tier: RewardTier
var clean_percent := 0.0
var rounds := 0
var objective_met := false
var dice: Array[RewardDie] = []


func adherents() -> int:
	return RewardRoll.adherents_in(dice)


func materials() -> Dictionary[GameData, int]:
	return RewardRoll.materials_in(dice)
