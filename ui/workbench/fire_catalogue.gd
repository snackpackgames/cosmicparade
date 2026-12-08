class_name FireCatalogue
extends VBoxContainer
## The Fire tab's catalogue: the same choice as the slot columns, laid out as one card per clay,
## glaze and atmosphere. The fuel is the kiln's pick for that atmosphere. A selected card shows
## both faces and fires up to as many as the scarcest material allows.
## https://github.com/snackpackgames/cosmicparade/issues/240

signal fired(tiles: Array[Tile])

const FACE_PREVIEW := preload("res://ui/workbench/face_preview.tscn")
const THUMBNAIL := preload("res://ui/tile_thumbnail/tile_thumbnail.tscn")
const COLUMNS := 6
const DISABLED_ALPHA := 0.45
const CARD_SIZE := Vector2(TileThumbnail.CATALOGUE + 16, TileThumbnail.CATALOGUE + 48)
const ATMOSPHERES: Array[Atmosphere.Kind] = [
	Atmosphere.Kind.OXIDATION, Atmosphere.Kind.REDUCTION
]

var kiln: Kiln
var reading: AltarReading
var clay: Clay
var glaze: Glaze
var atmosphere: Atmosphere.Kind = Atmosphere.Kind.OXIDATION

var _cards: Dictionary[String, Button] = {}
var _grid := GridContainer.new()
var _front: FacePreview
var _back: FacePreview
var _count := SpinBox.new()
var _fire := Button.new()


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_grid.columns = COLUMNS
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(COLUMNS * (CARD_SIZE.x + 4) + 12, 340)
	scroll.add_child(_grid)
	add_child(scroll)
	var detail := HBoxContainer.new()
	_front = FACE_PREVIEW.instantiate()
	_back = FACE_PREVIEW.instantiate()
	detail.add_child(_front)
	detail.add_child(_back)
	var controls := VBoxContainer.new()
	_count.min_value = 1
	_count.max_value = 1
	_count.value_changed.connect(_on_count_changed.unbind(1))
	controls.add_child(_count)
	_fire.pressed.connect(_on_fire_pressed)
	controls.add_child(_fire)
	detail.add_child(controls)
	add_child(detail)


func setup(new_kiln: Kiln, new_reading: AltarReading) -> void:
	kiln = new_kiln
	reading = new_reading
	_build_cards()
	var first_clay: Clay = kiln.roster.clays[0]
	for candidate in kiln.roster.clays:
		if kiln.clay_refusal(candidate, reading).is_empty():
			first_clay = candidate
			break
	select(first_clay, kiln.roster.glazes[0], Atmosphere.Kind.OXIDATION)


func card_count() -> int:
	return _cards.size()


func card_for(card_clay: Clay, card_glaze: Glaze, card_atmosphere: Atmosphere.Kind) -> Button:
	return _cards.get(_card_key(card_clay, card_glaze, card_atmosphere))


func count_control() -> SpinBox:
	return _count


func select(new_clay: Clay, new_glaze: Glaze, new_atmosphere: Atmosphere.Kind) -> void:
	clay = new_clay
	glaze = new_glaze
	atmosphere = new_atmosphere
	_refresh()


## How many of the selection can be fired now: 0 when its clay is locked.
func max_times() -> int:
	return kiln.most_firable(clay, glaze, kiln.fuel_for(atmosphere), reading)


## Fires up to `times` of the selection, never past `max_times()`, as one firing call.
func fire(times: int) -> Array[Tile]:
	var tiles := kiln.fire_many(
		clay, glaze, kiln.fuel_for(atmosphere), reading, mini(times, max_times())
	)
	if not tiles.is_empty():
		fired.emit(tiles)
	_refresh()
	return tiles


func _build_cards() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_cards.clear()
	for card_clay in kiln.roster.clays:
		for card_glaze in kiln.roster.glazes:
			for card_atmosphere in ATMOSPHERES:
				_add_card(card_clay, card_glaze, card_atmosphere)


# The card goes into the grid before its thumbnail is drawn, since a thumbnail draws only once it
# is in the tree.
func _add_card(card_clay: Clay, card_glaze: Glaze, card_atmosphere: Atmosphere.Kind) -> void:
	var tile := Tile.create(card_clay, card_glaze, card_atmosphere)
	var card := Button.new()
	_grid.add_child(card)
	card.toggle_mode = true
	card.custom_minimum_size = CARD_SIZE
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.add_child(box)
	var thumbnail: TileThumbnail = THUMBNAIL.instantiate()
	box.add_child(thumbnail)
	thumbnail.show_tile(tile)
	var label := Label.new()
	label.text = "%s · %s %s" % [card_clay.clay_name, card_glaze.glaze_name, tile.variant().look_name]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(TileThumbnail.CATALOGUE, 0)
	label.add_theme_font_size_override("font_size", 11)
	box.add_child(label)
	card.pressed.connect(select.bind(card_clay, card_glaze, card_atmosphere))
	_cards[_card_key(card_clay, card_glaze, card_atmosphere)] = card


func _refresh() -> void:
	if kiln == null:
		return
	for card_clay in kiln.roster.clays:
		for card_glaze in kiln.roster.glazes:
			for card_atmosphere in ATMOSPHERES:
				var card := card_for(card_clay, card_glaze, card_atmosphere)
				var refusal := kiln.clay_refusal(card_clay, reading)
				var fuel := kiln.fuel_for(card_atmosphere)
				if refusal.is_empty() and kiln.most_firable(card_clay, card_glaze, fuel, reading) == 0:
					refusal = "Out of stock"
				card.disabled = not refusal.is_empty()
				card.tooltip_text = refusal
				# The thumbnail doesn't grey out with the button, so a refused card is dimmed whole.
				card.modulate.a = DISABLED_ALPHA if card.disabled else 1.0
				card.set_pressed_no_signal(
					card_clay == clay and card_glaze == glaze and card_atmosphere == atmosphere
				)
	var tile := Tile.create(clay, glaze, atmosphere)
	_front.show_face(tile, true)
	_back.show_face(tile, false)
	var most := max_times()
	_count.max_value = maxi(most, 1)
	_count.value = clampi(int(_count.value), 1, maxi(most, 1))
	_count.editable = most > 1
	_fire.disabled = most == 0
	_fire.tooltip_text = card_for(clay, glaze, atmosphere).tooltip_text
	_on_count_changed()


func _on_fire_pressed() -> void:
	fire(int(_count.value))


func _on_count_changed() -> void:
	_fire.text = "Fire ×%d" % int(_count.value)


func _card_key(card_clay: Clay, card_glaze: Glaze, card_atmosphere: Atmosphere.Kind) -> String:
	return "%s|%s|%d" % [card_clay.get_instance_id(), card_glaze.get_instance_id(), card_atmosphere]
