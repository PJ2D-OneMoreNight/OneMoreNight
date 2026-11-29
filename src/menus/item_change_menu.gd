class_name ItemChangeMenu
extends Control

const CHOICES_PER_ROUND: int = 2
const LEVEL_SCENE: PackedScene = preload("res://src/menus/level_menu.tscn")
const ITEM_CHANGE_BUTTON_SCENE: PackedScene = preload("res://src/items/item_change_button.tscn")

@onready var instruction_label: Label = $CenterContainer/Panel/Margin/VBox/Instruction
@onready var item_choices: Control = $CenterContainer/Panel/Margin/VBox/ItemChoices
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel
@onready var skip_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/SkipButton

## Set by LevelMenu after _ready() runs. Buttons query this at drop time, not at creation time.
var inventory: Inventory

var _offered_scenes: Array[PackedScene] = []


func _ready() -> void:
	var current_scenes := ItemsManager.item_scenes.duplicate()
	_offered_scenes = ItemsManager.get_random_item_scenes(current_scenes, CHOICES_PER_ROUND)

	score_label.text = "Total score: %.1f" % DamageManager.score
	if _offered_scenes.size() != CHOICES_PER_ROUND:
		return
	_show_offers()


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

	if item_scene == null or ItemsManager.item_scenes.has(item_scene):
		push_error("ItemChangeMenu: replacement item scene is invalid or already owned.")
		return

	ItemsManager.item_scenes[spawner_index] = item_scene
	_return_to_level(true)


func _return_to_level(swapped_item: bool) -> void:
	if not LevelManager.can_advance_to_next_level():
		push_error("ItemChangeMenu: there is no next level to load.")
		return
	
	if swapped_item:
		for i in range(len(DamageManager.damage_multipliers)):
			DamageManager.damage_multipliers[i] += 0.1
	
	var error := get_tree().change_scene_to_packed(LEVEL_SCENE)
	if error != OK:
		push_error("ItemChangeMenu: could not return to the level (error %d)." % error)
		return
	if not LevelManager.advance_to_next_level():
		push_error("ItemChangeMenu: could not advance to the next level.")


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
	var item_count := _offered_scenes.size()
	var container_width := item_choices.size.x if item_choices.size.x > 0.0 else item_choices.custom_minimum_size.x
	var spacing := 260.0 if item_count <= 2 else 180.0
	var start := (container_width - spacing * (item_count - 1)) * 0.5
	var x := start + spacing * index
	button.position = Vector2(x, 100)
	item_choices.add_child(button)
	return button


func _clear_item_choices() -> void:
	for child in item_choices.get_children():
		item_choices.remove_child(child)
		child.queue_free()


func _on_skip_button_pressed() -> void:
	_return_to_level(false)


func _on_visibility_changed() -> void:
	if visible:
		score_label.text = "Total score: %.1f" % DamageManager.score
