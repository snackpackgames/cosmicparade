class_name ShrineOfferings
extends RefCounted
## Fruit offered at shrines: offering, swapping, pulling out, and the fruit picker that chooses
## what goes in. Part of the realm's scene layer like `SpiritScreens`: `Realm` owns it and hands it
## the fruit stock, the picker and a callable that redraws the board after an offering changes.
## https://github.com/snackpackgames/cosmicparade/issues/275

var stock: FruitStock
var _fruits: Array[Fruit]
var _picker: FruitPicker
var _redraw: Callable
# The shrine the picker was opened on, so the choice lands there.
var _piece: BoardPiece


func _init(
	fruit_stock: FruitStock, fruits: Array[Fruit], picker: FruitPicker, redraw: Callable
) -> void:
	stock = fruit_stock
	_fruits = fruits
	_picker = picker
	_redraw = redraw
	if _picker != null:
		_picker.chosen.connect(_on_chosen)
		_picker.closed.connect(_on_closed)


## Offers `fruit` at the shrine. A whole fruit goes in when one is held, otherwise the spare
## parades; a full shrine swaps, and its old offering goes back with the parades it had left. The
## ground follows at once, but spirits are judged only on a parade.
func offer(piece: BoardPiece, fruit: Fruit) -> void:
	var vessel := piece.vessel()
	if vessel == null or not stock.can_offer(fruit):
		return
	if vessel.holds_offering():
		stock.give_back(vessel.offering, vessel.parades_left)
	vessel.accept_offering(fruit, stock.take_for_offer(fruit))
	_redraw.call()


## Gives the shrine's offering back with the parades it had left, and empties it.
func pull_out(piece: BoardPiece) -> void:
	var vessel := piece.vessel()
	if vessel == null or not vessel.holds_offering():
		return
	stock.give_back(vessel.offering, vessel.parades_left)
	vessel.empty()
	_redraw.call()


## Why Pull out is refused on `piece`, or "" when there is an offering to pull out.
func pull_out_refusal(piece: BoardPiece) -> String:
	var vessel := piece.vessel()
	if vessel == null or not vessel.holds_offering():
		return RealmRing.EMPTY_VESSEL
	return ""


func open_picker(piece: BoardPiece) -> void:
	_piece = piece
	_picker.open(stock, _fruits)


func _on_chosen(fruit: Fruit) -> void:
	var piece := _piece
	_picker.close()
	_on_closed()
	if piece != null:
		offer(piece, fruit)


func _on_closed() -> void:
	_piece = null
