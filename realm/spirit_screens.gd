class_name SpiritScreens
extends RefCounted
## The realm's spirit screens: the spirit the player has selected and the card docked for it, the
## summon picker, and the roster of every spirit. Part of the realm's scene layer (`adr/0028`):
## `Realm` owns it and hands it the circle, the layer and the screens, and forwards its public
## calls here so the realm script stays one screen of wiring. It changes a record only through the
## circle: a gift, or the debug bond key. Summoning itself is the realm's, since it redraws the
## board.
## https://github.com/snackpackgames/cosmicparade/issues/277
## https://github.com/snackpackgames/cosmicparade/issues/278
## https://github.com/snackpackgames/cosmicparade/issues/279

var _circle: SpiritCircle
var _layer: SpiritLayer
var _card: SpiritCard
var _picker: SummonPicker
var _roster_screen: SpiritRosterScreen
var _ground: SpiritGround
var _stock: SpiritStock
var _roster: SpiritRoster
var _selected: Spirit
var _record: SpiritRecord


func _init(
	circle: SpiritCircle,
	layer: SpiritLayer,
	card: SpiritCard,
	picker: SummonPicker,
	roster_screen: SpiritRosterScreen,
	ground: SpiritGround,
	stock: SpiritStock,
	roster: SpiritRoster,
) -> void:
	_circle = circle
	_layer = layer
	_card = card
	_picker = picker
	_roster_screen = roster_screen
	_ground = ground
	_stock = stock
	_roster = roster
	_card.give_requested.connect(_give)
	_card.closed.connect(_clear)
	_roster_screen.give_requested.connect(_give_from_roster)


## Whether the card, the summon picker or the roster has the player's attention.
func is_open() -> bool:
	return _card.is_open() or _picker.is_open() or _roster_screen.is_open()


## The Altar ring's refusal for Summon: someone to call, and an arrangement to burn.
func summon_refusal(_piece: BoardPiece) -> String:
	if _circle.met_count() == 0:
		return "No spirits met yet"
	if _stock.arrangements <= 0:
		return "No flower arrangement"
	return ""


func open_summon_picker(_piece: BoardPiece) -> void:
	_picker.open(_circle, _stock)


## Every spirit, met or not, with each outline's hint. Any docked card closes first.
func open_roster() -> void:
	deselect()
	_roster_screen.open(_circle, _stock, _roster, _hints())


## Docks the spirit's card and rings its feet. An outline's card gives only its hint.
func select(spirit: Spirit) -> void:
	if _selected != null and _selected != spirit and is_instance_valid(_selected):
		_selected.set_selected(false)
	_selected = spirit
	_record = spirit.record
	spirit.set_selected(true)
	_show()


func selected() -> Spirit:
	return _selected


func deselect() -> void:
	_card.close()
	_clear()


## The spirit the player points at: with the mouse, the one a ray on the spirit layer hits;
## otherwise the one standing on the cursor's hex. True when one was selected.
func select_pointed(camera: Camera3D, mouse_point: Variant, hex: Vector2i) -> bool:
	var spirit: Spirit
	if mouse_point != null:
		spirit = _layer.spirit_under_pointer(camera, mouse_point)
	else:
		spirit = _layer.spirit_on_hex(hex)
	if spirit == null:
		return false
	select(spirit)
	return true


## Where an outline waits and why it has not come in, by the compass word for its shrine.
func outline_hint(record: SpiritRecord) -> String:
	return (
		"Something waits past the %s shrine. "
		+ "Its fruit is right; the ground around the shrine isn't, yet."
	) % _ground.compass(record.outline_shrine.hexes[0])


## DEBUG ONLY: the selected, met spirit's bond rises to the next tier's threshold. Nothing at the
## top tier, and nothing with no spirit selected.
func raise_bond() -> void:
	if _selected == null or _selected.outline or not _record.is_met():
		return
	if _circle.is_at_top_tier(_record):
		return
	var next_tier := _circle.tier_of(_record) + 1
	_circle.add_bond(_record, _circle.bond_for_tier(next_tier) - _record.bond)
	_show()


## After the layer syncs, on a tick or a summon, the selected spirit may have left or its node been
## replaced; either closes its card, and nothing reads the old node again. One that stays has its
## card read afresh.
func follow_sync() -> void:
	if _selected == null:
		return
	if _layer.spirit_for(_record) != _selected:
		_selected = null
		deselect()
		return
	_show()


func _give(gift: Gift) -> void:
	if _record == null:
		return
	_circle.give(_record, gift)
	_show()


func _give_from_roster(record: SpiritRecord, gift: Gift) -> void:
	_circle.give(record, gift)
	_roster_screen.select(record)


func _hints() -> Dictionary:
	var hints := {}
	for record in _circle.records:
		if record.outline_shrine != null:
			hints[record] = outline_hint(record)
	return hints


func _show() -> void:
	if _selected == null:
		return
	if _selected.outline:
		_card.show_outline(outline_hint(_record))
	else:
		_card.show_record(_record, _circle, _stock, _roster)


func _clear() -> void:
	if _selected != null and is_instance_valid(_selected):
		_selected.set_selected(false)
	_selected = null
	_record = null
