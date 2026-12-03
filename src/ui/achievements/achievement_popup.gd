class_name AchievementPopup
extends Control
## Slides an [AchievementCard] in from the left corner of the screen when an
## achievement is unlocked. Several unlocks are shown one after the other.
## Runs at normal speed during slow motion and while the game is paused.

## Distance from the corner of the screen.
@export var margin: Vector2 = Vector2(16, 16)
@export var slide_time: float = 0.35
## Time the popup stays on screen, between sliding in and out.
@export var display_time: float = 3.0

@onready var panel: PanelContainer = $Panel
## The [AchievementCard] inside the popup.
@onready var card = $Panel/Margin/VBox/AchievementCard

var _queue: Array[Dictionary] = []
var _showing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()


func show_achievement(achievement: Dictionary) -> void:
	_queue.append(achievement)
	if not _showing:
		_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_showing = false
		hide()
		return
	_showing = true

	card.setup(_queue.pop_front(), true)
	show()
	# Waits for the panel to fit its new content before measuring it.
	panel.modulate.a = 0.0
	await get_tree().process_frame
	panel.reset_size()
	var hidden_x := -panel.size.x - margin.x
	panel.position = Vector2(hidden_x, margin.y)
	panel.modulate.a = 1.0

	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_property(panel, "position:x", margin.x, slide_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(display_time)
	tween.tween_property(panel, "position:x", hidden_x, slide_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.finished.connect(_show_next)
