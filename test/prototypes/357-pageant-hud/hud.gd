extends CanvasLayer
## PROTOTYPE (#357) -- throwaway. Three HUD layouts over the same mock pageant, rebuilt from scratch
## on every refresh. The results panel is shared by all three.

signal card_chosen(card: int)
signal pass_pressed
signal withdraw_pressed
signal sail_home
signal variant_changed(variant: int)

const NAMES := ["A: Frame", "B: Sidebar", "C: Minimal"]
const DOMAIN_COLOURS := {
	"Forest": Color("3f9b4a"), "Flame": Color("e8682a"),
	"Wetland": Color("2a9fb0"), "Grassland": Color("d8c040"),
}

var variant := 0
var _root: Control


## A bar or a ring, filled to `value` with a notch at `target`.
class Meter extends Control:
	var value := 0.0
	var target := 0.75
	var ring := false

	func _draw() -> void:
		var fill := Color("7fe0a0") if value >= target else Color("c8d0a0")
		if ring:
			var centre := size * 0.5
			var radius := minf(size.x, size.y) * 0.5 - 8.0
			draw_arc(centre, radius, 0.0, TAU, 64, Color("2a2638"), 12.0, true)
			draw_arc(centre, radius, -PI / 2.0, -PI / 2.0 + TAU * value, 64, fill, 12.0, true)
			var notch := Vector2.from_angle(-PI / 2.0 + TAU * target)
			draw_line(centre + notch * (radius - 10), centre + notch * (radius + 10),
					Color.WHITE, 3.0)
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("2a2638"))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * value, size.y)), fill)
		draw_line(Vector2(size.x * target, -4), Vector2(size.x * target, size.y + 4),
				Color.WHITE, 3.0)


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


func set_variant(index: int) -> void:
	variant = wrapi(index, 0, NAMES.size())
	variant_changed.emit(variant)


func refresh(pageant, selected: int, camera_name: String) -> void:
	for child in _root.get_children():
		child.queue_free()
	if pageant.outcome != "":
		_results(pageant)
	else:
		[_frame, _sidebar, _minimal][variant].call(pageant, selected)
	var help := _label("PROTOTYPE #357   Tab: layout %s   C: camera (%s)   B: blight's next step"
			% [NAMES[variant], camera_name] + "   Click a tile, then a hex. Right-click drops.", 13)
	help.modulate = Color(1, 1, 1, 0.55)
	_place(help, Control.PRESET_BOTTOM_LEFT, Vector2(10, -4))


# --- A: Frame ------------------------------------------------------------------------------------

func _frame(pageant, selected: int) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 28)
	top.add_child(_label("Round %d / %d" % [pageant.round_number, pageant.ROUND_LIMIT], 22))
	top.add_child(_cleanse(pageant, Vector2(320, 22)))
	top.add_child(_label(_score_text(pageant), 22))
	_place(_panel(top), Control.PRESET_CENTER_TOP, Vector2(0, 12))
	var left := VBoxContainer.new()
	left.add_child(_label("Viewer demands", 18, Color("ffe6a0")))
	for index in pageant.DEMANDS.size():
		left.add_child(_demand_line(pageant, index))
	left.add_child(HSeparator.new())
	left.add_child(_label("Objective (+1 die)", 18, Color("ffe6a0")))
	left.add_child(_objective_line(pageant))
	left.add_child(HSeparator.new())
	left.add_child(_label("Blight spreads to %d hexes next" % pageant.next_blight().size(), 15,
			Color("e09070")))
	_place(_panel(left), Control.PRESET_TOP_LEFT, Vector2(12, 12))
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	for index in pageant.drawn.size():
		bottom.add_child(_card(pageant.drawn[index], index, selected, Vector2(120, 150)))
	bottom.add_child(_label("Bag\n%d / %d" % [pageant.bag.size(), pageant.bag_size], 18))
	_place(bottom, Control.PRESET_CENTER_BOTTOM, Vector2(0, -40))
	_place(_button("Pass", pass_pressed), Control.PRESET_BOTTOM_RIGHT, Vector2(-16, -60))
	_place(_button("Withdraw", withdraw_pressed), Control.PRESET_TOP_RIGHT, Vector2(-12, 12))


# --- B: Sidebar ----------------------------------------------------------------------------------

func _sidebar(pageant, selected: int) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.custom_minimum_size = Vector2(360, 860)
	column.add_child(_label("Round %d of %d" % [pageant.round_number, pageant.ROUND_LIMIT], 24))
	column.add_child(_label("Cleansed %d%%  (target %d%%)" % [pageant.cleansed() * 100,
			pageant.CLEANSE_TARGET * 100], 16))
	column.add_child(_cleanse(pageant, Vector2(330, 16)))
	column.add_child(_label(_score_text(pageant), 20))
	column.add_child(HSeparator.new())
	column.add_child(_label("Viewer demands", 17, Color("ffe6a0")))
	for index in pageant.DEMANDS.size():
		column.add_child(_demand_line(pageant, index))
	column.add_child(_label("Objective (+1 die)", 17, Color("ffe6a0")))
	column.add_child(_objective_line(pageant))
	column.add_child(_label("Blight spreads to %d hexes next" % pageant.next_blight().size(), 15,
			Color("e09070")))
	column.add_child(HSeparator.new())
	column.add_child(_label("Drawn  (bag %d / %d)" % [pageant.bag.size(), pageant.bag_size], 17,
			Color("ffe6a0")))
	for index in pageant.drawn.size():
		column.add_child(_card(pageant.drawn[index], index, selected, Vector2(330, 56)))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var actions := HBoxContainer.new()
	actions.add_child(_button("Pass", pass_pressed))
	actions.add_child(_button("Withdraw", withdraw_pressed))
	column.add_child(actions)
	_place(_panel(column), Control.PRESET_TOP_RIGHT, Vector2(-12, 12))


# --- C: Minimal ----------------------------------------------------------------------------------

func _minimal(pageant, selected: int) -> void:
	var meter := Meter.new()
	meter.ring = true
	meter.value = pageant.cleansed()
	meter.target = pageant.CLEANSE_TARGET
	meter.custom_minimum_size = Vector2(120, 120)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	var centre := CenterContainer.new()
	centre.add_child(meter)
	var percent := _label("%d%%" % (pageant.cleansed() * 100), 26)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	percent.custom_minimum_size = Vector2(120, 120)
	percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	centre.add_child(percent)
	stack.add_child(centre)
	var pips := ""
	for i in pageant.ROUND_LIMIT:
		pips += "●" if i < pageant.round_number else "○"
	var pip_label := _label(pips, 16)
	pip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(pip_label)
	_place(stack, Control.PRESET_CENTER_TOP, Vector2(0, 8))
	var score := VBoxContainer.new()
	score.add_child(_label(str(pageant.score), 48))
	score.add_child(_label(_tier_text(pageant), 15, Color("ffe6a0")))
	var chips := HBoxContainer.new()
	for index in pageant.DEMANDS.size():
		var demand: Dictionary = pageant.DEMANDS[index]
		var chip := _panel(_label("%s +%d  ×%d" % [demand["name"], demand["points"],
				pageant.demand_counts[index]], 14))
		chips.add_child(chip)
	score.add_child(chips)
	_place(score, Control.PRESET_TOP_LEFT, Vector2(18, 8))
	var tag := _panel(_label(("☑ " if pageant.objective_met else "☐ ")
			+ pageant.OBJECTIVES[pageant.objective], 14))
	_place(tag, Control.PRESET_TOP_RIGHT, Vector2(-16, 14))
	var fan := Control.new()
	var count: int = pageant.drawn.size()
	for index in count:
		var card := _card(pageant.drawn[index], index, selected, Vector2(110, 140))
		var lean := (index - (count - 1) / 2.0)
		card.position = Vector2(lean * 92.0 - 55.0, absf(lean) * 14.0 - (30 if index == selected
				else 0))
		card.rotation = deg_to_rad(lean * 8.0)
		card.pivot_offset = Vector2(55, 140)
		fan.add_child(card)
	_place(fan, Control.PRESET_CENTER_BOTTOM, Vector2(0, -180))
	var bag := _label("bag %d" % pageant.bag.size(), 15)
	_place(bag, Control.PRESET_CENTER_BOTTOM, Vector2(240, -60))
	var actions := HBoxContainer.new()
	actions.add_child(_button("Pass", pass_pressed))
	actions.add_child(_button("Withdraw", withdraw_pressed))
	_place(actions, Control.PRESET_BOTTOM_LEFT, Vector2(16, -40))


# --- results (shared) ----------------------------------------------------------------------------

func _results(pageant) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.custom_minimum_size = Vector2(480, 0)
	var title: String = {"Cleansed": "The ground is cleansed!", "Withdrew": "You withdrew",
			"Round limit": "The parade moves on"}[pageant.outcome]
	column.add_child(_label(title, 30, Color("ffe6a0")))
	column.add_child(_label("Cleansed %d%% of the ground in %d rounds" % [
			pageant.cleansed() * 100, pageant.round_number], 17))
	column.add_child(_label("Score %d: %s tier" % [pageant.score,
			pageant.TIERS[pageant.tier_index()]["name"]], 20))
	var reasons := ["1 base"]
	if pageant.outcome == "Cleansed":
		reasons.append("+2 cleanse")
	if pageant.objective_met:
		reasons.append("+1 objective")
	var noun := "die" if pageant.dice.size() == 1 else "dice"
	column.add_child(_label("%d %s (%s)" % [pageant.dice.size(), noun, ", ".join(reasons)], 17))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for face in pageant.dice:
		var die := _panel(_label("🎲\n" + face, 16))
		die.custom_minimum_size = Vector2(100, 80)
		row.add_child(die)
	column.add_child(row)
	column.add_child(_button("Sail home", sail_home))
	_place(_panel(column), Control.PRESET_CENTER, Vector2.ZERO)


# --- widgets -------------------------------------------------------------------------------------

func _score_text(pageant) -> String:
	return "Score %d   %s" % [pageant.score, _tier_text(pageant)]


func _tier_text(pageant) -> String:
	var tier: int = pageant.tier_index()
	var name: String = pageant.TIERS[tier]["name"]
	if tier + 1 < pageant.TIERS.size():
		var next: Dictionary = pageant.TIERS[tier + 1]
		return "%s  (%s at %d)" % [name, next["name"], next["min"]]
	return name


func _cleanse(pageant, size: Vector2) -> Control:
	var meter := Meter.new()
	meter.value = pageant.cleansed()
	meter.target = pageant.CLEANSE_TARGET
	meter.custom_minimum_size = size
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return meter


func _demand_line(pageant, index: int) -> Label:
	var demand: Dictionary = pageant.DEMANDS[index]
	return _label("%s   +%d each   ×%d" % [demand["name"], demand["points"],
			pageant.demand_counts[index]], 16)


func _objective_line(pageant) -> Label:
	return _label(("☑ " if pageant.objective_met else "☐ ")
			+ pageant.OBJECTIVES[pageant.objective], 16)


func _card(domain: String, index: int, selected: int, size: Vector2) -> Button:
	var card := Button.new()
	card.text = domain
	card.custom_minimum_size = size
	card.size = size
	card.focus_mode = Control.FOCUS_NONE
	var style := StyleBoxFlat.new()
	style.bg_color = DOMAIN_COLOURS[domain]
	style.set_corner_radius_all(10)
	style.set_border_width_all(4 if index == selected else 2)
	style.border_color = Color.WHITE if index == selected else Color(0, 0, 0, 0.5)
	for state in ["normal", "hover", "pressed"]:
		card.add_theme_stylebox_override(state, style)
	card.add_theme_font_size_override("font_size", 18)
	card.pressed.connect(func(): card_chosen.emit(index))
	return card


func _button(text: String, emitted: Signal) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(120, 40)
	button.pressed.connect(func(): emitted.emit())
	return button


func _label(text: String, font_size: int, colour := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	return label


func _panel(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.05, 0.14, 0.82)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(content)
	return panel


## Anchors `control` to a preset corner at its minimum size, then nudges it by `offset`.
func _place(control: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	_root.add_child(control)
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	control.offset_left += offset.x
	control.offset_right += offset.x
	control.offset_top += offset.y
	control.offset_bottom += offset.y
	if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]:
		control.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	elif preset in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER]:
		control.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT,
			Control.PRESET_CENTER_BOTTOM]:
		control.grow_vertical = Control.GROW_DIRECTION_BEGIN
