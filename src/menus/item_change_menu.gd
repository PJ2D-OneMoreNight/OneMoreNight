class_name ItemChangeMenu
extends Control

const CHOICES_PER_ROUND: int = 2
const LEVEL_SCENE_PATH: String = "res://src/menus/level_menu.tscn"
const ITEM_CHANGE_BUTTON_SCENE: PackedScene = preload("res://src/items/item_change_button.tscn")

@onready var instruction_label: Label = $CenterContainer/Panel/Margin/VBox/Instruction
@onready var item_choices: Control = $CenterContainer/Panel/Margin/VBox/ItemChoices
@onready var back_button: Button = $CenterContainer/Panel/Margin/Actions/BackButton

var _offered_scenes: Array[PackedScene] = []
var _selected_scene: PackedScene
var _inventory_scenes: Array[PackedScene] = []


func _ready() -> void:
	back_button.pressed.connect(_show_offers)
	_inventory_scenes = ItemsManager.item_scenes.duplicate()

	_offered_scenes = ItemsManager.get_random_item_scenes(_inventory_scenes, CHOICES_PER_ROUND)
	if _offered_scenes.size() != CHOICES_PER_ROUND:
		return

	_selected_scene = null
	_show_offers()


func _show_offers() -> void:
	_selected_scene = null
	instruction_label.text = "Escolhe um dos 2 itens disponíveis"
	back_button.hide()
	_clear_item_choices()
	for index in _offered_scenes.size():
		var button := _create_item_change_button(_offered_scenes[index], index)
		button.pressed.connect(_select_offered_item.bind(_offered_scenes[index]))


func _select_offered_item(item_scene: PackedScene) -> void:
	_selected_scene = item_scene
	instruction_label.text = "Agora escolhe no inventário o item a substituir"
	back_button.show()
	_clear_item_choices()
	for index in _inventory_scenes.size():
		var owned_scene := _inventory_scenes[index]
		var button := _create_item_change_button(owned_scene, index)
		button.pressed.connect(_replace_item.bind(index))


func _replace_item(inventory_index: int) -> void:
	if inventory_index < 0 or inventory_index >= ItemsManager.item_scenes.size():
		push_error("ItemChangeMenu: selected inventory item is no longer available.")
		return
	if _selected_scene == null or ItemsManager.item_scenes.has(_selected_scene):
		push_error("ItemChangeMenu: selected replacement item is invalid.")
		return

	ItemsManager.item_scenes[inventory_index] = _selected_scene
	_return_to_level()


func _add_to_open_slot() -> void:
	if ItemsManager.item_scenes.size() >= Inventory.ITEMS_PER_INVENTORY:
		push_error("ItemChangeMenu: inventory has no open slots.")
		return
	if _selected_scene == null or ItemsManager.item_scenes.has(_selected_scene):
		push_error("ItemChangeMenu: selected replacement item is invalid.")
		return

	ItemsManager.item_scenes.append(_selected_scene)
	_return_to_level()


func _return_to_level() -> void:
	if not LevelManager.can_advance_to_next_level():
		push_error("ItemChangeMenu: there is no next level to load.")
		return

	var error := get_tree().change_scene_to_file(LEVEL_SCENE_PATH)
	if error != OK:
		push_error("ItemChangeMenu: could not return to the level (error %d)." % error)
		return
	if not LevelManager.advance_to_next_level():
		push_error("ItemChangeMenu: could not advance to the next level.")


func _create_item_change_button(item_scene: PackedScene, index: int) -> ItemChangeButton:
	var button := ITEM_CHANGE_BUTTON_SCENE.instantiate() as ItemChangeButton
	if button == null:
		push_error("ItemChangeMenu: item change button scene is invalid.")
		return null

	button.item_scene = item_scene
	var item_count := _offered_scenes.size() if _selected_scene == null else _inventory_scenes.size()
	var spacing := 260.0 if item_count <= 2 else 180.0
	var start := (item_choices.size.x - spacing * (item_count - 1)) * 0.5
	button.position = Vector2(start + spacing * index, 100)
	item_choices.add_child(button)
	return button


func _clear_item_choices() -> void:
	for child in item_choices.get_children():
		item_choices.remove_child(child)
		child.queue_free()
