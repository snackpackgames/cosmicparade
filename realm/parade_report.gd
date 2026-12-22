class_name ParadeReport
extends RefCounted
## What one passing parade changed in the circle: who met, returned, departed or had a summon end,
## each in roster order, and which shrines' offerings lapsed.
## https://github.com/snackpackgames/cosmicparade/issues/359

var met: Array[SpiritRecord] = []
var returned: Array[SpiritRecord] = []
var departed: Array[SpiritRecord] = []
var summons_ended: Array[SpiritRecord] = []
var lapsed: Array[BoardPiece] = []

var _before: Dictionary[SpiritRecord, SpiritRecord.State] = {}


## Remembers every spirit's state before the parade passes.
static func begin(circle: SpiritCircle) -> ParadeReport:
	var report := ParadeReport.new()
	for record in circle.records:
		report._before[record] = record.state
	return report


## Compares the circle with what `begin` remembered.
func finish(circle: SpiritCircle, lapsed_pieces: Array[BoardPiece]) -> void:
	lapsed = lapsed_pieces
	for record in circle.records:
		var before: SpiritRecord.State = _before.get(record, record.state)
		if before == SpiritRecord.State.UNMET and record.is_present():
			met.append(record)
		elif before == SpiritRecord.State.AWAY and record.is_present():
			returned.append(record)
		elif (
			before == SpiritRecord.State.VISITING
			and record.state == SpiritRecord.State.AWAY
		):
			departed.append(record)
		if (
			before == SpiritRecord.State.SUMMONED
			and record.state != SpiritRecord.State.SUMMONED
		):
			summons_ended.append(record)
