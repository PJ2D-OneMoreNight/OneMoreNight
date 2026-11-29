class_name DurabilityBar extends ProgressBar

var target_value: float
var keep_visible: bool = false

func update_durability(new_value: float) -> void:
	target_value = new_value

func _process(delta: float) -> void:
	value = lerp(value, target_value, delta * 3)

	if !keep_visible and absf(value - target_value) < 0.5:
		hide()
