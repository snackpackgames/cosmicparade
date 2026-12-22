class_name Objective
extends GameData
## A solo objective: a larger, once-only structure goal that adds a reward die when first met
## (#347, #353).
## https://github.com/snackpackgames/cosmicparade/issues/353

@export var structure: Structure
## How many must stand at once, or for a cascade, how many flips by effect in one cascade.
@export var count: int = 1
@export var objective_text: String
