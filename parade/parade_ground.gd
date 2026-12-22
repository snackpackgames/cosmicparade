class_name ParadeGround
extends GameData
## One parade ground: its size, where its blight starts, how fast it spreads, and what ends the
## pageant on it (#346, #347, #351). Its numbers are placeholders.
## https://github.com/snackpackgames/cosmicparade/issues/351

const FIRST_PATH := "res://data/parade/ground/first_ground.tres"

@export var ground_name: String
@export var radius: int = 3
@export var starting_blight: Array[Vector2i] = []
## How many hexes the blight takes at the end of each round.
@export var spread: int = 2
@export var round_limit: int = 10
## The clean percentage that wins the pageant.
@export var cleanse_target: int = 75
## Each pageant draws three demands and three objective offers from these (#353).
@export var demand_pool: Array[Demand] = []
@export var objective_pool: Array[Objective] = []
## The final score reaches one of these, and its faces are what the dice roll (#354).
@export var reward_tiers: Array[RewardTier] = []


## A fresh board for one pageant, each call a new one.
func board() -> ParadeBoard:
	return ParadeBoard.new(radius, starting_blight)
