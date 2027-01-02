class_name ItemChangeMenu
extends Control

const CHOICES_PER_ROUND: int = 2
const ITEM_CHANGE_BUTTON_SCENE: PackedScene = preload("res://src/items/item_change_button.tscn")

## Title shown for each rank achieved in the round (BBCode).
const RANK_TITLES: Dictionary[String, String] = {
	"F": "If you're reading this, you might just be cheating.",
	"D": "I was barely even hurt.",
	"C": "Ouch, I got a scratch.",
	"B": "That one really stung.",
	"A": "Somehow, I'm still breathing.",
	"S": "I should be dead, but I'm not.",
}

## Emitted when the player is done with this menu, either by swapping an item or skipping.
signal finished(swapped_item: bool)

@onready var subtitle_label: RichTextLabel = $CenterContainer/Panel/Margin/VBox/SubTitle
@onready var item_choices: Control = $CenterContainer/Panel/Margin/VBox/ItemChoices
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel
@onready var actions_container: HBoxContainer = $CenterContainer/Panel/Margin/VBox/Actions
## Above the tutorial, for the item being dragged.
@onready var drag_layer: CanvasLayer = $DragLayer
@onready var skip_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/SkipButton

## Set by LevelMenu after _ready() runs. Buttons query this at drop time, not at creation time.
var inventory: Inventory

var _offered_scenes: Array[PackedScene] = []
var _offer_buttons: Array[ItemChangeButton] = []
var _debug_mode: bool = false
var _default_skip_text: String = ""


func _ready() -> void:
	_default_skip_text = skip_button.text


## Rolls a fresh set of offers and shows the menu. Called every time a level is completed.
## [param rank] is the rank achieved in the round and picks the title.
func open(rank: String = "") -> void:
	_debug_mode = false
	actions_container.visible = false
	skip_button.text = _default_skip_text
	subtitle_label.text = RANK_TITLES.get(rank, RANK_TITLES["D"])
	_offered_scenes = ItemsManager.get_random_item_scenes(ItemsManager.item_scenes.duplicate(), CHOICES_PER_ROUND)
	score_label.text = "Total score: %.1f" % DamageManager.score
	if _offered_scenes.size() == CHOICES_PER_ROUND:
		_show_offers()
	else:
		_clear_item_choices()
	show()


## Opens the menu in debug mode with every item available to swap onto the shelf.
func open_all() -> void:
	_debug_mode = true
	actions_container.visible = true
	skip_button.text = "Close"
	subtitle_label.text = "Debug: choose any item to swap."
	_offered_scenes = ItemsManager.item_change_scenes.duplicate()
	score_label.text = "Total score: %.1f" % DamageManager.score
	_show_offers()
	show()


## Where the offered items are on screen, in viewport coordinates.
func get_offer_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for button in _offer_buttons:
		rects.append(button.get_frame_rect())
	return rects


func _show_offers() -> void:
	_clear_item_choices()
	for index in _offered_scenes.size():
		var button := _create_item_change_button(_offered_scenes[index], index)
		# Bind the offered scene so the handler knows which item was dropped
		button.dropped.connect(_on_button_dropped.bind(button, _offered_scenes[index]))


## Called when any offered ItemChangeButton is released.
## Checks which inventory slot (if any) is under the mouse and performs the swap.
func _on_button_dropped(_button: ItemChangeButton, item_scene: PackedScene) -> void:
	if inventory == null:
		push_error("ItemChangeMenu: inventory is not assigned.")
		return

	var hovered := inventory.get_hovered_spawner()
	if hovered == null:
		return

	var spawner_index := _get_spawner_index(hovered)
	if spawner_index < 0:
		push_error("ItemChangeMenu: hovered spawner was not found in the inventory.")
		return

	if item_scene == null or (not _debug_mode and ItemsManager.item_scenes.has(item_scene)):
		push_error("ItemChangeMenu: replacement item scene is invalid or already owned.")
		return

	ItemsManager.set_item_scene(spawner_index, item_scene)
	inventory.replace_item(hovered, item_scene)
	_return_to_level(true)


func _return_to_level(swapped_item: bool) -> void:
	_debug_mode = false
	finished.emit(swapped_item)


## Returns the index of [param spawner] within the inventory's live spawner list, or -1.
func _get_spawner_index(spawner: ItemSpawner) -> int:
	var spawners := inventory.get_item_spawners()
	for i in spawners.size():
		if spawners[i] == spawner:
			return i
	return -1


func _create_item_change_button(item_scene: PackedScene, index: int) -> ItemChangeButton:
	var button := ITEM_CHANGE_BUTTON_SCENE.instantiate() as ItemChangeButton
	if button == null:
		push_error("ItemChangeMenu: item change button scene is invalid.")
		return null

	button.item_scene = item_scene
	button.drag_layer = drag_layer
	var item_count := _offered_scenes.size()
	var container_width := item_choices.size.x if item_choices.size.x > 0.0 else item_choices.custom_minimum_size.x
	var container_height := item_choices.size.y if item_choices.size.y > 0.0 else item_choices.custom_minimum_size.y
	if item_count <= 2:
		var spacing := 260.0
		var start := (container_width - spacing * (item_count - 1)) * 0.5
		button.position = Vector2(start + spacing * index, 100.0)
	else:
		var cols := 4
		var rows := ceili(float(item_count) / float(cols))
		var col := index % cols
		var row := index / cols
		var items_in_row := mini(cols, item_count - row * cols)
		var col_spacing := 180.0
		var row_spacing := 140.0
		var start_x := (container_width - col_spacing * (items_in_row - 1)) * 0.5
		var start_y := (container_height - row_spacing * (rows - 1)) * 0.5
		button.position = Vector2(start_x + col_spacing * col, start_y + row_spacing * row)
	item_choices.add_child(button)
	_offer_buttons.append(button)
	return button


func _clear_item_choices() -> void:
	for button in _offer_buttons:
		button.get_parent().remove_child(button)
		button.queue_free()
	_offer_buttons.clear()


func _on_skip_button_pressed() -> void:
	_return_to_level(false)


func _on_visibility_changed() -> void:
	# A layer does not hide with its parent.
	if drag_layer != null:
		drag_layer.visible = is_visible_in_tree()
	if visible:
		score_label.text = "Total score: %.1f" % DamageManager.score
