extends Control
## Lists every achievement (unlocked or not) each time the overlay is opened, in
## list order. Two per row, or one per row on mobile and on narrow screens.

const CARD_SCENE: PackedScene = preload("res://src/ui/achievements/achievement_card.tscn")

@export var achievements_per_row: int = 2
## Narrowest a card can be before the list falls back to one achievement per row.
@export var min_card_width: float = 420.0
## Space between the achievements of a row.
@export var row_separation: int = 32
## Space between the panel and the sides of the screen on mobile (fraction of the
## screen width). On desktop the panel keeps the anchors set in the scene.
@export_range(0.0, 0.5) var mobile_side_margin: float = 0.03
@export_range(0.0, 0.5) var mobile_vertical_margin: float = 0.04

@onready var title_label: Label = $Panel/Margin/VBox/Header/Title
@onready var panel: PanelContainer = $Panel
@onready var scroll: ScrollContainer = $Panel/Margin/VBox/Scroll
@onready var achievement_list: VBoxContainer = $Panel/Margin/VBox/Scroll/AchievementList

var _cards: Array[Control] = []
var _columns: int = 0


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	scroll.resized.connect(_arrange_cards)
	if is_mobile():
		panel.anchor_left = mobile_side_margin
		panel.anchor_right = 1.0 - mobile_side_margin
		panel.anchor_top = mobile_vertical_margin
		panel.anchor_bottom = 1.0 - mobile_vertical_margin


static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _on_visibility_changed() -> void:
	if visible:
		_populate()


func _populate() -> void:
	for card in _cards:
		card.queue_free()
	_cards.clear()

	var achievements := AchievementManager.get_achievements()
	for achievement in achievements:
		var card = CARD_SCENE.instantiate()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cards.append(card)
		card.setup(achievement, AchievementManager.is_unlocked(achievement["id"]))

	_columns = 0
	_arrange_cards()
	title_label.text = "ACHIEVEMENTS  %d/%d" % [
		AchievementManager.get_unlocked_count(), achievements.size()
	]


## How many achievements fit in a row right now.
func _get_columns() -> int:
	if is_mobile():
		return 1
	var columns := maxi(achievements_per_row, 1)
	while columns > 1 and (scroll.size.x - row_separation * (columns - 1)) / columns < min_card_width:
		columns -= 1
	return columns


## Puts the cards in rows, in list order, each taking an equal part of its row
## (with 2: one on the left half, one on the right half).
func _arrange_cards() -> void:
	var columns := _get_columns()
	if columns == _columns or _cards.is_empty():
		return
	_columns = columns

	for card in _cards:
		if card.get_parent() != null:
			card.get_parent().remove_child(card)
	for row in achievement_list.get_children():
		achievement_list.remove_child(row)
		row.queue_free()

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
