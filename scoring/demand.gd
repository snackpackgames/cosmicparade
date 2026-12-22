class_name Demand
extends GameData
## A viewer demand: it pays its points each time its structure newly forms (#353).
## https://github.com/snackpackgames/cosmicparade/issues/353

@export var structure: Structure
@export var points: int = 1
