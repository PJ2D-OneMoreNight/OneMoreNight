class_name DurabilityBar extends ProgressBar

var target_value: float
var keep_visible: bool = false

func _ready() -> void:
	# Only animates while shown, so the bars of every placed item don't run each frame.
	set_process(visible)

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(visible)

func update_durability(new_value: float) -> void:
	target_value = new_value
	set_process(visible)

func _process(delta: float) -> void:
	value = lerp(value, target_value, delta * 3)

	if absf(value - target_value) < 0.5:
		if keep_visible:
			value = target_value
			set_process(false)
		else:
			hide()
