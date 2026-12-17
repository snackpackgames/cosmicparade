class_name Inventory
extends Control
## The Inventory on the realm's HUD: a button below the Spirits button that counts what is in the
## Storeroom and opens the full menu, and a pinned shell, the tray or the drawer, that keeps the
## Storeroom in view while the menu is closed. A new player starts with the tray. The menu's pin
## buttons choose the shell, and Minimize unpins it, leaving only the HUD button. The choice is not
## saved, because saving is not built yet.
##
## A lift from the menu closes the menu first, so the carry starts on a clear board, then asks the
## realm to lift; a slot in the shell asks the same way. The realm binds it to its Storeroom and
## its refusal and standing text; the Inventory reads them and takes nothing.
## https://github.com/snackpackgames/cosmicparade/issues/327
## https://github.com/snackpackgames/cosmicparade/issues/334
## https://github.com/snackpackgames/cosmicparade/issues/335

signal lift_requested(definition: PieceDefinition)

const BUTTON_TEXT := "Inventory · %d"
const MENU_SCENE := preload("res://ui/inventory/inventory_menu.tscn")
const TRAY := &"tray"
const DRAWER := &"drawer"
const NONE := &""
const PULSE_SCALE := 1.25
const PULSE_SECONDS := 0.4

## Which shell shows while the menu is closed: `TRAY`, `DRAWER` or `NONE`.
var pinned: StringName = TRAY

var _storeroom: Storeroom
var _refusal: Callable
var _standing: Callable
var _button := Button.new()
var _tray := StoreroomTray.new()
var _drawer := StoreroomDrawer.new()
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
	for shell: Control in [_tray, _drawer]:
		add_child(shell)
		shell.slot_pressed.connect(lift_requested.emit)
		shell.full_menu_requested.connect(open_menu)
		shell.minimize_requested.connect(minimize)
	add_child(_menu)
	_menu.lift_requested.connect(_on_lift_requested)
	_menu.pin_requested.connect(pin)
	_menu.closed.connect(_show_shell)
	_show_total()
	_show_shell()


func bind(storeroom: Storeroom, refusal: Callable, standing: Callable) -> void:
	_storeroom = storeroom
	_refusal = refusal
	_standing = standing
	_storeroom.changed.connect(_show_total)
	_tray.show_entries(storeroom, refusal, standing)
	_drawer.show_entries(storeroom, refusal, standing)
	_show_total()


func open_menu() -> void:
	if _storeroom == null or is_menu_open():
		return
	_menu.open(_storeroom, _refusal, _standing)
	_show_shell()


func close_menu() -> void:
	_menu.close()


func toggle_menu() -> void:
	if is_menu_open():
		close_menu()
	else:
		open_menu()


func is_menu_open() -> bool:
	return _menu.is_open()


## Pins `kind`, `TRAY` or `DRAWER`, and closes the menu so the shell shows.
func pin(kind: StringName) -> void:
	pinned = kind
	close_menu()
	_show_shell()


## Unpins: only the HUD button is left.
func minimize() -> void:
	pinned = NONE
	_show_shell()


## Folds the drawer to its rail during a carry. The tray stays open, so it ignores this.
func set_carrying(carrying: bool, piece_name: String) -> void:
	_drawer.set_carrying(carrying, piece_name)


## Where a returning piece lands: its slot in the pinned tray, its row in the pinned drawer (its
## chip while the drawer is a rail), or the HUD button when nothing is pinned or the shell has no
## place for it.
func target_position(definition: PieceDefinition) -> Vector2:
	var target := _target_for(definition)
	return target.get_global_rect().get_center()


## Pulses the control a return to `definition` lands on, as the cabinet indicator does.
func pulse(definition: PieceDefinition) -> void:
	var target := _target_for(definition)
	target.pivot_offset = target.size / 2.0
	var tween := target.create_tween()
	tween.tween_property(target, "scale", Vector2.ONE * PULSE_SCALE, PULSE_SECONDS / 2.0)
	tween.tween_property(target, "scale", Vector2.ONE, PULSE_SECONDS / 2.0)


func hud_button() -> Button:
	return _button


func menu() -> InventoryMenu:
	return _menu


func tray() -> StoreroomTray:
	return _tray


func drawer() -> StoreroomDrawer:
	return _drawer


func _on_lift_requested(definition: PieceDefinition) -> void:
	_menu.close()
	lift_requested.emit(definition)


func _target_for(definition: PieceDefinition) -> Control:
	var target: Control = null
	if _tray.is_visible_in_tree():
		target = _tray.slot_for(definition)
	elif _drawer.is_visible_in_tree():
		target = _drawer.chip_for(definition) if _drawer.is_rail() else _drawer.row_for(definition)
	return target if target != null else _button


# The pinned shell shows exactly when the menu is closed.
func _show_shell() -> void:
	_tray.visible = pinned == TRAY and not is_menu_open()
	_drawer.visible = pinned == DRAWER and not is_menu_open()


func _show_total() -> void:
	_button.text = BUTTON_TEXT % (_storeroom.total() if _storeroom != null else 0)
