class_name SpiritDefinition
extends GameData
## An authored spirit: who it is, what draws it, and what it likes to be given.

@export var spirit_name: String = ""
@export var domain: Domain.Kind = Domain.Kind.FOREST
@export var colour: Color = Color.WHITE
@export var attraction: AttractionCondition
@export var liked: Array[Gift] = []
@export var loved: Array[Gift] = []
@export var parting_seed: Fruit
