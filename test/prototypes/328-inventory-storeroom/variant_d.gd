extends Control
## PROTOTYPE (#328) -- D: all three, chosen after trying A, B and C. The full-screen menu (A) is the
## hub, and from it the player pins a tray (B) or a drawer (C) as their standing Inventory. The
## pinned shell has a Full menu button and a Minimize button; minimizing unpins and leaves only
## A's HUD button. Closing the full menu, or lifting from it, returns to whatever is pinned.

const VariantA := preload("res://variant_a.gd")
const VariantB := preload("res://variant_b.gd")
const VariantC := preload("res://variant_c.gd")

var main: Control
## "hud", "full", "tray" or "drawer": which shell is showing.
var mode := "tray"
## "tray", "drawer" or "": the player's pinned choice.
var pinned := "tray"
var shell: Control
var controls: Control


func _ready() -> void:
	main.state_changed.connect(_place_controls)
	_show()


func toggle() -> void:
	if mode == "full":
		_close_full()
	else:
		_open_full()


func is_open() -> bool:
	return mode == "full"


func blocks_board() -> bool:
	return shell.blocks_board()


func return_target(key: String) -> Vector2:
	return shell.return_target(key)


func on_carry_started() -> void:
	if shell.has_method("on_carry_started"):
		shell.on_carry_started()


func pin(kind: String) -> void:
	pinned = kind
	mode = kind
	_show()


func minimize() -> void:
	pinned = ""
	mode = "hud"
	_show()


func _open_full() -> void:
	mode = "full"
	_show()


func _close_full() -> void:
	mode = pinned if pinned != "" else "hud"
	_show.call_deferred()


func _show() -> void:
	if shell != null:
		shell.queue_free()
	match mode:
		"hud", "full":
			shell = VariantA.new()
			shell.open = mode == "full"
			shell.closed.connect(_on_full_closed)
			shell.opened.connect(_on_full_opened)
		"tray":
			shell = VariantB.new()
		"drawer":
			shell = VariantC.new()
			shell.embedded = true
	shell.main = main
	shell.size = size
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shell)
	_place_controls()


func _on_full_opened() -> void:
	mode = "full"
	_place_controls()


func _on_full_closed() -> void:
	if mode == "full":
		_close_full()


# D's own buttons sit on top of the shell, beside the part of it they belong to.
func _place_controls() -> void:
	if controls != null:
		controls.queue_free()
	controls = Control.new()
	controls.size = size
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls)
	match mode:
		"full":
			_button("Pin as tray", Vector2(140, 680), pin.bind("tray"), pinned == "tray")
			_button("Pin as drawer", Vector2(280, 680), pin.bind("drawer"), pinned == "drawer")
		"tray":
			_button("⤢ Full menu (I)", Vector2(725, 748), _open_full)
			_button("▾ Minimize", Vector2(725, 795), minimize)
		"drawer":
			var origin := Vector2(830, 680) if main.carry.is_empty() else Vector2(1000, 580)
			_button("⤢ Full menu (I)", origin, _open_full)
			_button("▸ Minimize", origin + Vector2(0, 40), minimize)


func _button(text: String, at: Vector2, action: Callable, current := false) -> void:
	var button := Button.new()
	button.text = text + ("  ✓" if current else "")
	button.position = at
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	controls.add_child(button)
