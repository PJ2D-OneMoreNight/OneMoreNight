class_name BloodCounter
extends Control
## Shows how much blood the player has to buy bloodied items (see
## [method DamageManager.get_blood]): the amount, with a blood drop next to it.
## It sits on top of the shelf and is anchored to it, so it resizes with the
## shelf; the font size follows the counter's height.

## Font size as a fraction of the counter's height.
@export_range(0.1, 1.0) var font_height_ratio: float = 0.7
@export var min_font_size: int = 8

@onready var amount_label: Label = $AmountLabel

var _shown_amount: int = -1


func _ready() -> void:
	resized.connect(_update_font_size)
	_update_font_size()
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	var amount := DamageManager.get_blood()
	if amount == _shown_amount:
		return
	_shown_amount = amount
	amount_label.text = str(amount)


func _update_font_size() -> void:
	var font_size := maxi(roundi(size.y * font_height_ratio), min_font_size)
	amount_label.add_theme_font_size_override("font_size", font_size)
