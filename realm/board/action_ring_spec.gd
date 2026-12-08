class_name ActionRingSpec
extends GameData
## The capability to offer an action ring: the verbs a piece lists when it is selected, in order.
## Its presence on a `PieceDefinition` is the capability (`adr/0018`); what each verb does is the
## realm's to register, so a verb with no handler shows disabled.
## https://github.com/snackpackgames/cosmicparade/issues/239

@export var actions: Array[StringName] = []
