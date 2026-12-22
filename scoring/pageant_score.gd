class_name PageantScore
extends RefCounted
## Keeps a pageant's score: each demand pays when its structure newly forms, and the objective is
## met once, the first time it holds (#347, #353).
## https://github.com/snackpackgames/cosmicparade/issues/353

var objective: Objective
var points := 0
var objective_met := false

var _demands: Array[Demand] = []
var _paid: Dictionary[Demand, int] = {}
var _cascade_flips := 0


func _init(demands: Array[Demand]) -> void:
	_demands = demands.duplicate()


## A new cascade: the cascade objective counts flips within one cascade only.
func begin_cascade() -> void:
	_cascade_flips = 0


## What this event pays, read while the board shows that moment: one PAID per demand it forms,
## then OBJECTIVE_MET the first time the objective holds.
func hear(event: PageantEvent, board: ParadeBoard) -> Array[PageantEvent]:
	var result: Array[PageantEvent] = []
	for demand in _demands:
		if demand.structure.is_formed_by(event, board):
			points += demand.points
			_paid[demand] = times_paid(demand) + 1
			var paid := PageantEvent.of(PageantEvent.Kind.PAID, event.hex)
			paid.shape = event.shape
			paid.text = demand.structure.describe()
			paid.amount = demand.points
			result.append(paid)
	if objective == null or objective_met:
		return result
	var structure := objective.structure
	if structure.kind == Structure.Kind.CASCADE:
		if structure.is_formed_by(event, board):
			_cascade_flips += 1
		objective_met = _cascade_flips >= objective.count
	else:
		objective_met = structure.standing(board) >= objective.count
	if objective_met:
		var met := PageantEvent.of(PageantEvent.Kind.OBJECTIVE_MET, event.hex)
		met.text = objective.objective_text
		result.append(met)
	return result


func times_paid(demand: Demand) -> int:
	return _paid.get(demand, 0)
