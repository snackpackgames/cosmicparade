class_name SpiritCircle
extends RefCounted
## Every spirit's record in this realm, and the rules that move them: judging shrines on a
## parade, summoning, gifts and bond, and the boons present spirits project. The realm calls it in
## the parade tick's order; nothing here reads the board except what it is handed.
## https://github.com/snackpackgames/cosmicparade/issues/273

signal changed

var records: Array[SpiritRecord] = []

var _roster: SpiritRoster
var _rules: SpiritRules
var _stock: SpiritStock


func _init(roster: SpiritRoster, rules: SpiritRules, stock: SpiritStock) -> void:
	_roster = roster
	_rules = rules
	_stock = stock
	for spirit in roster.spirits:
		records.append(SpiritRecord.new(spirit))


func record_for(spirit: SpiritDefinition) -> SpiritRecord:
	for record in records:
		if record.definition == spirit:
			return record
	return null


func met_count() -> int:
	var count := 0
	for record in records:
		if record.is_met():
			count += 1
	return count


## 0 until met, so tier I comes at meeting.
func tier_of(record: SpiritRecord) -> int:
	if not record.is_met():
		return 0
	return _rules.tier_for(record.bond)


## Tick step 1: summons count down, and this parade's gifts and lustres reset. A summon that
## reaches 0 has ended; `judge` decides where the spirit goes.
func begin_parade() -> void:
	for record in records:
		record.gifted_this_parade = false
		record.lustres_used = 0
		if record.state == SpiritRecord.State.SUMMONED:
			record.summon_left -= 1
	changed.emit()


## Tick step 2: every spirit judged against one snapshot of the shrines and zones, in roster
## order. Shrines are tried in hex order.
func judge(shrines: Array[BoardPiece], zones: Array[InfluenceZone]) -> void:
	var ordered := _in_hex_order(shrines)
	for record in records:
		record.outline_shrine = null
		match record.state:
			SpiritRecord.State.VISITING:
				_judge_visitor(record, ordered)
			SpiritRecord.State.SUMMONED:
				if record.summon_left <= 0:
					_end_summon(record, ordered)
			_:
				_judge_arrival(record, ordered, zones)
	changed.emit()


func summon_refusal(record: SpiritRecord) -> String:
	if not record.is_met():
		return "Not met yet"
	if record.state == SpiritRecord.State.SUMMONED:
		return "Already summoned"
	if _stock.arrangements <= 0:
		return "No flower arrangement"
	return ""


## The refusal, or "" once summoned.
func summon(record: SpiritRecord) -> String:
	var refusal := summon_refusal(record)
	if refusal != "":
		return refusal
	_stock.take_arrangement()
	record.state = SpiritRecord.State.SUMMONED
	record.summon_left = _rules.summon_parades
	changed.emit()
	return ""


func gift_refusal(record: SpiritRecord, gift: Gift) -> String:
	if not record.is_present():
		return "Not in the realm"
	if record.gifted_this_parade:
		return "Gifted this parade"
	if _stock.gifts(gift) <= 0:
		return "No %s left" % gift.gift_name
	return ""


## The refusal, or "" once given. Giving is how a taste is discovered.
func give(record: SpiritRecord, gift: Gift) -> String:
	var refusal := gift_refusal(record, gift)
	if refusal != "":
		return refusal
	_stock.take_gift(gift)
	record.discovered[gift] = true
	record.gifted_this_parade = true
	add_bond(record, _points_for(record.taste_of(gift)))
	return ""


func add_bond(record: SpiritRecord, points: int) -> void:
	record.bond += points
	changed.emit()


## How far its bond has come from this tier toward the next, 0 to 1; 1 at the top tier.
func progress_of(record: SpiritRecord) -> float:
	return _rules.progress(record.bond)


func is_at_top_tier(record: SpiritRecord) -> bool:
	return tier_of(record) >= _rules.highest_tier()


## The bond a spirit needs to stand at the tier.
func bond_for_tier(tier: int) -> int:
	return _rules.tier_thresholds[tier - 1]


## Only a summoned spirit lustres, at most its bond tier per parade.
func lustres_left(record: SpiritRecord) -> int:
	if record.state != SpiritRecord.State.SUMMONED:
		return 0
	return maxi(0, tier_of(record) - record.lustres_used)


func summoned() -> Array[SpiritRecord]:
	var result: Array[SpiritRecord] = []
	for record in records:
		if record.state == SpiritRecord.State.SUMMONED:
			result.append(record)
	return result


## The lustres the spirit's list offers, at every tier.
func lustres_of(record: SpiritRecord) -> Array[Lustre]:
	var list := _roster.lustre_list_for(record.definition)
	if list == null:
		return []
	return list.lustres


func lustre_refusal(record: SpiritRecord, chosen: Lustre) -> String:
	if record.state != SpiritRecord.State.SUMMONED or not chosen in lustres_of(record):
		return "Only a summoned spirit lustres"
	if chosen.tier > tier_of(record):
		return "Needs bond tier %s" % SpiritRules.ROMAN[chosen.tier]
	if lustres_left(record) <= 0:
		return "No lustres left this parade"
	return ""


## One copy of the tile lustred by the spirit, spending one of this parade's lustres. Null when
## the spirit or the kiln refuses, and then nothing is spent.
## https://github.com/snackpackgames/cosmicparade/issues/278
func lustre(record: SpiritRecord, kiln: Kiln, tile: Tile, chosen: Lustre) -> Tile:
	if lustre_refusal(record, chosen) != "":
		return null
	var lustred := kiln.lustre(tile, chosen)
	if lustred == null:
		return null
	record.lustres_used += 1
	changed.emit()
	return lustred


## A visitor's boon reaches out from its shrine and a summoned spirit's from the Altar. Absent
## spirits, and a summon with no Altar to stand at, project nothing.
func boon_zones(altar_hexes: Array[Vector2i]) -> Array[InfluenceZone]:
	var zones: Array[InfluenceZone] = []
	for record in records:
		var domain := record.definition.domain
		if record.state == SpiritRecord.State.VISITING:
			zones.append(
				InfluenceZone.project(domain, record.shrine.hexes, _rules.visitor_boon_reach)
			)
		elif record.state == SpiritRecord.State.SUMMONED and not altar_hexes.is_empty():
			zones.append(InfluenceZone.project(domain, altar_hexes, _rules.summon_boon_reach))
	return zones


# A visitor stays while its own shrine is placed and still holds one of its fruit; the minimums
# are not re-checked. Otherwise it leaves its parting seed and goes.
func _judge_visitor(record: SpiritRecord, shrines: Array[BoardPiece]) -> void:
	if shrines.has(record.shrine) and _holds_its_fruit(record, record.shrine):
		return
	_stock.add_seed(record.definition.parting_seed)
	_go_away(record)


# An ended summon visits the first shrine holding its fruit, the one it visited before first.
# With no fruit anywhere it goes away, without a seed.
func _end_summon(record: SpiritRecord, shrines: Array[BoardPiece]) -> void:
	var candidates := shrines.duplicate()
	if candidates.has(record.shrine):
		candidates.erase(record.shrine)
		candidates.push_front(record.shrine)
	for shrine: BoardPiece in candidates:
		if _holds_its_fruit(record, shrine):
			_visit(record, shrine)
			return
	_go_away(record)


# An unmet or away spirit arrives at the first shrine holding its fruit whose hex meets every
# minimum. An unmet one that does not arrive but whose fruit is offered shows an outline there.
func _judge_arrival(
	record: SpiritRecord, shrines: Array[BoardPiece], zones: Array[InfluenceZone]
) -> void:
	var outline: BoardPiece = null
	for shrine in shrines:
		if not _holds_its_fruit(record, shrine):
			continue
		var counts := Elevation.zone_counts(shrine.hexes[0], zones)
		if record.definition.attraction.meets(counts):
			_visit(record, shrine)
			return
		if outline == null:
			outline = shrine
	if record.state == SpiritRecord.State.UNMET:
		record.outline_shrine = outline


func _visit(record: SpiritRecord, shrine: BoardPiece) -> void:
	record.state = SpiritRecord.State.VISITING
	record.shrine = shrine
	record.summon_left = 0


func _go_away(record: SpiritRecord) -> void:
	record.state = SpiritRecord.State.AWAY
	record.shrine = null
	record.summon_left = 0


func _holds_its_fruit(record: SpiritRecord, shrine: BoardPiece) -> bool:
	var vessel := shrine.vessel()
	return (
		vessel != null
		and vessel.holds_offering()
		and record.definition.attraction.accepts(vessel.offering)
	)


func _points_for(taste: SpiritRecord.Taste) -> int:
	match taste:
		SpiritRecord.Taste.LOVED:
			return _rules.loved_points
		SpiritRecord.Taste.LIKED:
			return _rules.liked_points
	return _rules.neutral_points


# Shrines by their first hex, `x` then `y`. A shrine carried off the board has no hexes and is
# never a candidate.
func _in_hex_order(shrines: Array[BoardPiece]) -> Array[BoardPiece]:
	var ordered: Array[BoardPiece] = []
	for shrine in shrines:
		if not shrine.hexes.is_empty():
			ordered.append(shrine)
	ordered.sort_custom(
		func(a: BoardPiece, b: BoardPiece) -> bool:
			var first := a.hexes[0]
			var second := b.hexes[0]
			return first.x < second.x or (first.x == second.x and first.y < second.y)
	)
	return ordered
