class_name RewardFace
extends GameData
## One face of a reward die: it pays an amount of adherents, or of one clay, glaze or fuel.

enum Kind { ADHERENTS, CLAY, GLAZE, FUEL }

@export var kind: Kind = Kind.ADHERENTS
@export var amount: int = 1
@export var weight: float = 1.0
