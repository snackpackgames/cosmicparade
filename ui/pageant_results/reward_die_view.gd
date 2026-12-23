class_name RewardDieView
extends Label
## One reward die on the results panel: a blank face until it lands, then what it paid.

const UNLANDED := "?"

var die: RewardDie


func _init(rolled: RewardDie) -> void:
	die = rolled
	text = UNLANDED
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	custom_minimum_size = Vector2(150, 44)
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var chip := StyleBoxFlat.new()
	chip.bg_color = Color(0.16, 0.14, 0.26)
	chip.border_color = Color(0.85, 0.75, 0.45)
	chip.set_border_width_all(2)
	chip.set_corner_radius_all(8)
	chip.set_content_margin_all(8)
	add_theme_stylebox_override("normal", chip)


func land() -> void:
	text = face_text(die)


func has_landed() -> bool:
	return text != UNLANDED


## `"%d adherents"`, or `"%d %s"` with the item's name.
static func face_text(rolled: RewardDie) -> String:
	if rolled.item == null:
		return "%d adherents" % rolled.face.amount
	return "%d %s" % [rolled.face.amount, RewardText.item_name(rolled.item)]
