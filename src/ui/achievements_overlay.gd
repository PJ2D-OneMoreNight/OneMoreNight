extends Control
## Lists every achievement (unlocked or not) each time the overlay is opened.
## In list order, two per row.

const CARD_SCENE: PackedScene = preload("res://src/ui/achievements/achievement_card.tscn")
const ACHIEVEMENTS_PER_ROW: int = 2
## Space between the achievements of a row.
const ROW_SEPARATION: int = 32

@onready var title_label: Label = $Panel/Margin/VBox/Header/Title
@onready var achievement_list: VBoxContainer = $Panel/Margin/VBox/Scroll/AchievementList


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if visible:
		_populate()


func _populate() -> void:
	for child in achievement_list.get_children():
		achievement_list.remove_child(child)
		child.queue_free()

	# In list order, [constant ACHIEVEMENTS_PER_ROW] per row, each taking an
	# equal part of the row (with 2: one on the left half, one on the right half).
	var achievements := AchievementManager.get_achievements()
	var row: HBoxContainer = null
	for index in achievements.size():
		if index % ACHIEVEMENTS_PER_ROW == 0:
			row = _create_row()
		var achievement := achievements[index]
		var card = CARD_SCENE.instantiate()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		card.setup(achievement, AchievementManager.is_unlocked(achievement["id"]))

	# Keeps the last card in its own part of the row when the row is not full.
	if row != null:
		while row.get_child_count() < ACHIEVEMENTS_PER_ROW:
			var spacer := Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(spacer)

	title_label.text = "ACHIEVEMENTS  %d/%d" % [
		AchievementManager.get_unlocked_count(), achievements.size()
	]


func _create_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ROW_SEPARATION)
	achievement_list.add_child(row)
	return row
