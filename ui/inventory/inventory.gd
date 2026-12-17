class_name Inventory
extends Control
## The Inventory on the realm's HUD: a button below the Spirits button that counts what is in the
## Storeroom and opens the full menu. A lift closes the menu first, so the carry starts on a clear
## board, then asks the realm to lift. The realm binds it to its Storeroom and its refusal and
## standing text; the Inventory reads them and takes nothing.
## https://github.com/snackpackgames/cosmicparade/issues/327
## https://github.com/snackpackgames/cosmicparade/issues/334

signal lift_requested(definition: PieceDefinition)

const BUTTON_TEXT := "Inventory · %d"
const MENU_SCENE := preload("res://ui/inventory/inventory_menu.tscn")

var _storeroom: Storeroom
var _refusal: Callable
var _standing: Callable
var _button := Button.new()
var _menu: InventoryMenu = MENU_SCENE.instantiate()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_button.offset_left = -196.0
	_button.offset_right = -16.0
	_button.offset_top = 100.0
	_button.offset_bottom = 132.0
	_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(open_menu)
	add_child(_button)
	add_child(_menu)
	_menu.lift_requested.connect(_on_lift_requested)
	_show_total()


func bind(storeroom: Storeroom, refusal: Callable, standing: Callable) -> void:
	_storeroom = storeroom
	_refusal = refusal
	_standing = standing
	_storeroom.changed.connect(_show_total)
	_show_total()


func open_menu() -> void:
	if _storeroom == null or is_menu_open():
		return
	_menu.open(_storeroom, _refusal, _standing)


func close_menu() -> void:
	_menu.close()


func toggle_menu() -> void:
	if is_menu_open():
		close_menu()
	else:
		open_menu()


func is_menu_open() -> bool:
	return _menu.is_open()


func hud_button() -> Button:
	return _button


func menu() -> InventoryMenu:
	return _menu


func _on_lift_requested(definition: PieceDefinition) -> void:
	_menu.close()
	lift_requested.emit(definition)


func _show_total() -> void:
	_button.text = BUTTON_TEXT % (_storeroom.total() if _storeroom != null else 0)
