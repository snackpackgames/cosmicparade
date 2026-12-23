class_name ParadeSidebar
extends PanelContainer
## The pageant's sidebar, down the right of the screen (#357): the round and how clean the ground
## is, the score and its tier, the demands and the objective, the blight's next step, the drawn
## tiles, the tile under the cursor, and Pass and Withdraw. It reads the pageant and acts only
## through its signals. While a log plays, `hear` steps the shown score one payment at a time;
## `refresh` lands on the pageant as it stands.
## https://github.com/snackpackgames/cosmicparade/issues/357

signal bag_chosen(index: int)
signal objective_chosen(index: int)
signal tile_chosen(index: int)
signal pass_pressed
signal withdraw_pressed

const HINT := "Hover a tile to read it"
const EMPTY_BAG := "Your bag is empty"

var meter := CleanseMeter.new()
var pass_button := Button.new()
var withdraw_button := Button.new()

var _pageant: Pageant
var _enabled := true
var _focusable := true
var _inspected: PlacedTile
var _shown_points := 0
var _shown_paid: Dictionary[Demand, int] = {}
var _shown_met := false

var _content := VBoxContainer.new()
var _landing := VBoxContainer.new()
var _landing_demands := VBoxContainer.new()
var _ground_rules := Label.new()
var _prompt := Label.new()
var _choices := VBoxContainer.new()
var _choice_list: Array[Button] = []
var _turn := VBoxContainer.new()
var _round := Label.new()
var _cleansed := Label.new()
var _score := Label.new()
var _demands := VBoxContainer.new()
var _objective := Label.new()
var _blight := Label.new()
var _drawn := Label.new()
var _rows := VBoxContainer.new()
var _empty := Label.new()
var _inspect := VBoxContainer.new()
var _hint := Label.new()
var _row_list: Array[TileRow] = []
var _inspect_row: TileRow


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	custom_minimum_size = Vector2(Parade.SIDEBAR_WIDTH, 0)
	offset_left = -Parade.SIDEBAR_WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.14, 0.96)
	style.set_content_margin_all(16)
	add_theme_stylebox_override("panel", style)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_content)
	_empty.text = EMPTY_BAG
	_hint.text = HINT
	for label: Label in [
		_round, _cleansed, _score, _objective, _blight, _drawn, _empty, _hint, _ground_rules, _prompt
	]:
		_wrap(label)
	pass_button.text = "Pass"
	withdraw_button.text = "Withdraw"
	pass_button.pressed.connect(pass_pressed.emit)
	withdraw_button.pressed.connect(withdraw_pressed.emit)
	var buttons := HBoxContainer.new()
	buttons.add_child(pass_button)
	buttons.add_child(withdraw_button)
	for container: VBoxContainer in [_landing, _turn]:
		container.add_theme_constant_override("separation", 8)
		_content.add_child(container)
	for node: Control in [_landing_demands, _ground_rules, _prompt, _choices]:
		_landing.add_child(node)
	for node: Control in [
		_round, meter, _cleansed, _score, _demands, _objective, _blight, _drawn, _rows, _empty,
		_inspect, _hint, buttons,
	]:
		_turn.add_child(node)


func bind(pageant: Pageant) -> void:
	_pageant = pageant
	refresh()


## Shows the pageant as it stands: on landing, the choice to make; in a turn, the turn.
func refresh() -> void:
	var landing := _pageant.phase in [Pageant.Phase.CHOOSE_BAG, Pageant.Phase.CHOOSE_OBJECTIVE]
	_landing.visible = landing
	_turn.visible = not landing
	_clear(_choices)
	_choice_list = [] as Array[Button]
	if landing:
		_show_landing()
		return
	_shown_points = _pageant.score.points
	_shown_met = _pageant.score.objective_met
	_shown_paid.clear()
	for demand in _pageant.demands:
		_shown_paid[demand] = _pageant.score.times_paid(demand)
	var ground := _pageant.ground
	_round.text = "Round %d of %d" % [_pageant.round_number, ground.round_limit]
	meter.value = _pageant.board.clean_percent()
	meter.target = ground.cleanse_target
	_cleansed.text = "Cleansed %d%% (target %d%%)" % [
		int(_pageant.board.clean_percent()), ground.cleanse_target
	]
	_blight.text = "The blight spreads to %d spaces next" % _pageant.next_blight().size()
	_show_score()
	_show_draw()
	_show_inspected()


## Steps the shown score by one event of a log that is still playing.
func hear(event: PageantEvent) -> void:
	if _pageant == null:
		return
	if event.kind == PageantEvent.Kind.PAID:
		_shown_points += event.amount
		for demand in _pageant.demands:
			if demand.structure.describe() == event.text:
				_shown_paid[demand] = _shown_paid.get(demand, 0) + 1
				break
		_show_score()
	elif event.kind == PageantEvent.Kind.OBJECTIVE_MET:
		_shown_met = true
		_show_score()


## Reads a placed tile in the inspect section; null clears it.
func inspect(placed: PlacedTile) -> void:
	_inspected = placed
	_show_inspected()


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	_apply_buttons()


## False while a tile is in hand, so a pad's press places it instead of pressing a button.
func set_focusable(focusable: bool) -> void:
	_focusable = focusable
	_apply_buttons()


## The landing's buttons: one per bag, or one per objective offer. Empty in a turn.
func choices() -> Array[Button]:
	return _choice_list


func rows() -> Array[TileRow]:
	return _row_list


func inspect_row() -> TileRow:
	return _inspect_row


## Every shown line outside the tile rows, top to bottom.
func texts() -> PackedStringArray:
	var result := PackedStringArray()
	for label: Label in _content.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and not _in_row(label) and not label.is_queued_for_deletion():
			result.append(label.text)
	return result


func _show_landing() -> void:
	_clear(_landing_demands)
	for demand in _pageant.demands:
		var label := Label.new()
		label.text = "%s  +%d" % [demand.structure.describe(), demand.points]
		_wrap(label)
		_landing_demands.add_child(label)
	var ground := _pageant.ground
	_ground_rules.text = "The blight spreads %d spaces a round · %d rounds · cleanse %d%%" % [
		ground.spread, ground.round_limit, ground.cleanse_target
	]
	var choosing_bag := _pageant.phase == Pageant.Phase.CHOOSE_BAG
	_prompt.text = "Pick a bag" if choosing_bag else "Pick an objective (+1 die)"
	var texts: Array[String] = []
	if choosing_bag:
		for bag in _pageant.bags:
			texts.append("%s · %d tiles" % [bag.bag_name, bag.tiles.size()])
	else:
		for objective in _pageant.objective_offers:
			texts.append(objective.objective_text)
	var chosen := bag_chosen if choosing_bag else objective_chosen
	for index in texts.size():
		var button := Button.new()
		button.text = texts[index]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(chosen.emit.bind(index))
		_choices.add_child(button)
		_choice_list.append(button)


func _show_score() -> void:
	var tiers := _pageant.ground.reward_tiers
	var tier := RewardTier.reached(tiers, _shown_points)
	var next: RewardTier = null
	for candidate in tiers:
		if candidate.min_score > _shown_points and (
			next == null or candidate.min_score < next.min_score
		):
			next = candidate
	var tier_name := tier.tier_name if tier != null else ""
	_score.text = "Score %d · %s" % [_shown_points, tier_name]
	if next != null:
		_score.text += " (%s at %d)" % [next.tier_name, next.min_score]
	_clear(_demands)
	for demand in _pageant.demands:
		var label := Label.new()
		label.text = "%s  +%d  ×%d" % [
			demand.structure.describe(), demand.points, _shown_paid.get(demand, 0)
		]
		_wrap(label)
		_demands.add_child(label)
	var objective := _pageant.score.objective
	_objective.visible = objective != null
	if objective != null:
		_objective.text = "%s%s · +1 die" % ["✓ " if _shown_met else "", objective.objective_text]


func _show_draw() -> void:
	_drawn.text = "Drawn (bag %d / %d)" % [_pageant.tiles_in_bag(), _pageant.bag_total]
	_clear(_rows)
	_row_list = [] as Array[TileRow]
	for index in _pageant.drawn.size():
		var row := TileRow.new()
		_rows.add_child(row)
		row.show_tile(_pageant.drawn[index])
		row.pressed.connect(tile_chosen.emit.bind(index))
		_row_list.append(row)
	_empty.visible = _pageant.drawn.is_empty()
	_apply_buttons()


func _show_inspected() -> void:
	_clear(_inspect)
	_inspect_row = null
	_hint.visible = _inspected == null
	if _inspected == null:
		return
	_inspect_row = TileRow.new()
	_inspect_row.disabled = true
	_inspect_row.focus_mode = Control.FOCUS_NONE
	_inspect.add_child(_inspect_row)
	_inspect_row.show_placed(_inspected, _pageant.charges_on(_inspected))


func _apply_buttons() -> void:
	var buttons: Array[Button] = [pass_button, withdraw_button]
	buttons.append_array(_row_list)
	for button in buttons:
		button.disabled = not _enabled
		button.focus_mode = Control.FOCUS_ALL if _focusable else Control.FOCUS_NONE


# A wrapped label asks for no width of its own, so no line can push the panel wider.
func _wrap(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _in_row(node: Node) -> bool:
	var parent := node.get_parent()
	while parent != null and parent != _content:
		if parent is TileRow:
			return true
		parent = parent.get_parent()
	return false


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
