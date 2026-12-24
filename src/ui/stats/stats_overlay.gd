class_name StatsOverlay extends Control
## The player's stats: a panel with every achievement (unlocked or not) in a scrollable list, and the
## top scores in a small box of their own beside it. Everything is filled in again each time the
## overlay is opened.

signal closed

const CARD_SCENE: PackedScene = preload("res://src/ui/achievements/achievement_card.tscn")
## How many of the best scores are shown.
const TOP_SCORES_SHOWN: int = 3

@export var achievements_per_row: int = 2
## Space between the achievements of a row.
@export var row_separation: int = 32
## Space between the boxes and the sides of the screen on mobile (fraction of the
## screen width). On desktop the layout keeps the anchors set in the scene.
@export_range(0.0, 0.5) var mobile_side_margin: float = 0.03
@export_range(0.0, 0.5) var mobile_vertical_margin: float = 0.04

@onready var layout: BoxContainer = $Layout
@onready var close_button: Button = $Layout/Panel/Margin/VBox/Header/CloseButton
@onready var achievements_title: Label = $Layout/Panel/Margin/VBox/Header/Title
@onready var scroll: ScrollContainer = $Layout/Panel/Margin/VBox/Scroll
@onready var achievement_list: VBoxContainer = $Layout/Panel/Margin/VBox/Scroll/AchievementList
@onready var leaderboard_box: PanelContainer = $Layout/LeaderboardBox
@onready var score_list: VBoxContainer = $Layout/LeaderboardBox/VBox/ScoreList

var _cards: Array[Control] = []


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	close_button.pressed.connect(closed.emit)
	if is_mobile():
		layout.anchor_left = mobile_side_margin
		layout.anchor_right = 1.0 - mobile_side_margin
		layout.anchor_top = mobile_vertical_margin
		layout.anchor_bottom = 1.0 - mobile_vertical_margin
		# Too narrow for a box at the side: the top scores box goes above the achievements instead.
		layout.vertical = true
		layout.move_child(leaderboard_box, 0)
		leaderboard_box.size_flags_horizontal = Control.SIZE_FILL


static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _on_visibility_changed() -> void:
	if not visible:
		return
	_populate_scores()
	_populate_achievements()
	scroll.scroll_vertical = 0


#region Top scores

func _populate_scores() -> void:
	for entry in score_list.get_children():
		score_list.remove_child(entry)
		entry.queue_free()

	# DamageManager keeps the best scores already sorted from best to worst.
	var scores: Array[float] = DamageManager.highscores
	if scores.is_empty():
		_add_score_entry("No scores yet")
		return
	for index in mini(scores.size(), TOP_SCORES_SHOWN):
		_add_score_entry("%d.  %.1f" % [index + 1, scores[index]])


func _add_score_entry(entry_text: String) -> void:
	var entry := Label.new()
	entry.text = entry_text
	entry.add_theme_font_size_override("font_size", 20)
	score_list.add_child(entry)

#endregion


#region Achievements

func _populate_achievements() -> void:
	for card in _cards:
		card.queue_free()
	_cards.clear()

	var achievements := AchievementManager.get_achievements()
	for achievement in achievements:
		var card = CARD_SCENE.instantiate()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cards.append(card)
		card.setup(achievement, AchievementManager.is_unlocked(achievement["id"]))

	_arrange_cards()
	achievements_title.text = "ACHIEVEMENTS  %d/%d" % [
		AchievementManager.get_unlocked_count(), achievements.size()
	]


## How many achievements go in each row.
func _get_columns() -> int:
	return 1 if is_mobile() else maxi(achievements_per_row, 1)


## Puts the cards in rows, in list order, each taking an equal part of its row
## (with 2: one on the left half, one on the right half).
func _arrange_cards() -> void:
	for row in achievement_list.get_children():
		achievement_list.remove_child(row)
		row.queue_free()

	var columns := _get_columns()
	var row: HBoxContainer = null
	for index in _cards.size():
		if index % columns == 0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", row_separation)
			achievement_list.add_child(row)
		row.add_child(_cards[index])

	# Keeps the last card in its own part of the row when the row is not full.
	if row != null:
		while row.get_child_count() < columns:
			var spacer := Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(spacer)

#endregion
