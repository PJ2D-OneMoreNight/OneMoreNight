extends Control
## The player's stats in one place: the leaderboard (best scores) and the achievements, each on its own
## tab. Everything is filled in again each time the overlay is opened.

const CARD_SCENE: PackedScene = preload("res://src/ui/achievements/achievement_card.tscn")

enum Tab { LEADERBOARD, ACHIEVEMENTS }

@export var achievements_per_row: int = 2
## Space between the achievements of a row.
@export var row_separation: int = 32
## Space between the panel and the sides of the screen on mobile (fraction of the
## screen width). On desktop the panel keeps the anchors set in the scene.
@export_range(0.0, 0.5) var mobile_side_margin: float = 0.03
@export_range(0.0, 0.5) var mobile_vertical_margin: float = 0.04

@onready var panel: PanelContainer = $Panel
@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton
@onready var leaderboard_tab: Button = $Panel/Margin/VBox/Tabs/LeaderboardTab
@onready var achievements_tab: Button = $Panel/Margin/VBox/Tabs/AchievementsTab
@onready var leaderboard_page: Control = $Panel/Margin/VBox/LeaderboardPage
@onready var score_list: VBoxContainer = $Panel/Margin/VBox/LeaderboardPage/ScoreList
@onready var achievements_page: Control = $Panel/Margin/VBox/AchievementsPage
@onready var achievement_list: VBoxContainer = $Panel/Margin/VBox/AchievementsPage/AchievementList

var _cards: Array[Control] = []


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	close_button.pressed.connect(hide)
	var tab_group := ButtonGroup.new()
	for tab_button: Button in [leaderboard_tab, achievements_tab]:
		tab_button.toggle_mode = true
		tab_button.button_group = tab_group
	leaderboard_tab.pressed.connect(_show_tab.bind(Tab.LEADERBOARD))
	achievements_tab.pressed.connect(_show_tab.bind(Tab.ACHIEVEMENTS))
	if is_mobile():
		panel.anchor_left = mobile_side_margin
		panel.anchor_right = 1.0 - mobile_side_margin
		panel.anchor_top = mobile_vertical_margin
		panel.anchor_bottom = 1.0 - mobile_vertical_margin


static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _on_visibility_changed() -> void:
	if not visible:
		return
	_populate_leaderboard()
	_populate_achievements()
	_show_tab(Tab.LEADERBOARD)


func _show_tab(tab: Tab) -> void:
	leaderboard_tab.set_pressed_no_signal(tab == Tab.LEADERBOARD)
	achievements_tab.set_pressed_no_signal(tab == Tab.ACHIEVEMENTS)
	leaderboard_page.visible = tab == Tab.LEADERBOARD
	achievements_page.visible = tab == Tab.ACHIEVEMENTS


#region Leaderboard

func _populate_leaderboard() -> void:
	for entry in score_list.get_children():
		score_list.remove_child(entry)
		entry.queue_free()

	# DamageManager only keeps the best scores, already sorted from best to worst.
	var scores: Array[float] = DamageManager.highscores
	if scores.is_empty():
		_add_score_entry("No scores yet")
		return
	for index in scores.size():
		_add_score_entry("%d.  %.1f" % [index + 1, scores[index]])


func _add_score_entry(entry_text: String) -> void:
	var entry := Label.new()
	entry.text = entry_text
	entry.add_theme_font_size_override("font_size", 22)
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
	achievements_tab.text = "Achievements  %d/%d" % [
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
