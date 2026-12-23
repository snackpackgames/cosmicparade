class_name PageantResults
extends Control
## The results panel a pageant ends on (#347, #354): how it ended, the score and tier, then the
## reward dice landing one at a time and Sail home. It rolls nothing: the dice show what the
## result already holds. A click during the roll lands every die at once and presses nothing.
## https://github.com/snackpackgames/cosmicparade/issues/354

signal sail_home

const TITLES := {
	PageantResult.Outcome.CLEANSED: "The ground is cleansed!",
	PageantResult.Outcome.ROUND_LIMIT: "The rounds ran out",
	PageantResult.Outcome.WITHDREW: "You withdrew",
}
const WIDTH := 560.0

## How long each die takes to land; the summary comes one die's time after the last.
@export var die_seconds := 0.6

var sail_button := Button.new()

var _panel := PanelContainer.new()
var _layout := VBoxContainer.new()
var _lines := VBoxContainer.new()
var _dice_row := HFlowContainer.new()
var _summary := Label.new()
var _views: Array[RewardDieView] = []
var _result: PageantResult
var _wait := 0.0
var _rolling := false
var _sailed := false


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.55)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := _panel
	panel.custom_minimum_size.x = WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.14, 0.95)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)
	_layout.add_theme_constant_override("separation", 10)
	panel.add_child(_layout)
	_lines.add_theme_constant_override("separation", 10)
	_layout.add_child(_lines)
	_dice_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_layout.add_child(_dice_row)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.visible = false
	_layout.add_child(_summary)
	sail_button.text = "Sail home"
	sail_button.visible = false
	_layout.add_child(sail_button)
	sail_button.pressed.connect(_on_sail_pressed)


func open(result: PageantResult) -> void:
	_clear()
	_result = result
	_line(TITLES[result.outcome])
	_line("Cleansed %d%% in %d rounds" % [int(result.clean_percent), result.rounds])
	if result.tier != null:
		_line("Score %d · %s tier" % [result.score, result.tier.tier_name])
	else:
		_line("Score %d" % result.score)
	_line(dice_line(result))
	for die in result.dice:
		var view := RewardDieView.new(die)
		_views.append(view)
		_dice_row.add_child(view)
	_summary.text = RewardText.line(result.adherents(), result.materials())
	_summary.visible = false
	sail_button.visible = false
	_sailed = false
	visible = true
	_rolling = true
	_wait = 0.0
	_land_due()


## Lands every die still rolling, then shows the summary and Sail home.
func finish() -> void:
	if not _rolling:
		return
	for view in _views:
		view.land()
	_end_roll()


## Where the panel sits on screen.
func panel_rect() -> Rect2:
	return _panel.get_global_rect()


func is_open() -> bool:
	return visible


func is_rolling() -> bool:
	return _rolling


## `"%d dice: 1 base"`, with `" + 2 cleanse"` and `" + 1 objective"` when earned.
static func dice_line(result: PageantResult) -> String:
	var count := 1
	var text := "1 base"
	if result.outcome == PageantResult.Outcome.CLEANSED:
		count += 2
		text += " + 2 cleanse"
	if result.objective_met:
		count += 1
		text += " + 1 objective"
	return "%d %s: %s" % [count, "die" if count == 1 else "dice", text]


## The text of each line outside the dice, in order, the summary once it shows.
func lines() -> Array[String]:
	var texts: Array[String] = []
	for child in _lines.get_children():
		texts.append((child as Label).text)
	if _summary.visible:
		texts.append(_summary.text)
	return texts


## What each landed die paid, in order.
func landed() -> Array[String]:
	var texts: Array[String] = []
	for view in _views:
		if view.has_landed():
			texts.append(view.text)
	return texts


func _process(delta: float) -> void:
	if not _rolling:
		return
	_wait -= delta
	_land_due()


func _gui_input(event: InputEvent) -> void:
	if _rolling and event is InputEventMouseButton and event.pressed:
		accept_event()
		finish()


func _unhandled_input(event: InputEvent) -> void:
	if not _rolling:
		return
	if event.is_action_pressed("realm_lift_or_place") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		finish()


# The next unlanded die lands each time a die's time runs out; after the last, the summary.
func _land_due() -> void:
	while _rolling and _wait <= 0.0:
		var next := _next_unlanded()
		if next == null:
			_end_roll()
			return
		next.land()
		_wait += die_seconds


func _next_unlanded() -> RewardDieView:
	for view in _views:
		if not view.has_landed():
			return view
	return null


func _end_roll() -> void:
	_rolling = false
	_summary.visible = not _summary.text.is_empty()
	sail_button.visible = true
	if is_inside_tree():
		sail_button.grab_focus()


func _on_sail_pressed() -> void:
	if _sailed:
		return
	_sailed = true
	sail_home.emit()


func _line(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lines.add_child(label)


func _clear() -> void:
	_views.clear()
	for box: Container in [_lines, _dice_row]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
