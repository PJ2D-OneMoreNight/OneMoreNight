class_name ItemChangeMenu
extends Control

const CHOICES_PER_ROUND: int = 2
const LEVEL_SCENE_PATH: String = "res://src/menus/level_menu.tscn"

@onready var instruction_label: Label = $CenterContainer/Panel/Margin/VBox/Instruction
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel
@onready var item_grid: GridContainer = $CenterContainer/Panel/Margin/VBox/ItemGrid
@onready var back_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/BackButton
@onready var skip_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/SkipButton

var _offered_scenes: Array[PackedScene] = []
var _selected_scene: PackedScene
var _inventory_scenes: Array[PackedScene] = []


func _ready() -> void:
	back_button.pressed.connect(_show_offers)
	_inventory_scenes = ItemsManager.item_scenes.duplicate()

	score_label.text = "Score: %.1f" % DamageManager.score

	_offered_scenes = ItemsManager.get_random_item_scenes(_inventory_scenes, CHOICES_PER_ROUND)
	if _offered_scenes.size() != CHOICES_PER_ROUND:
		return

	_selected_scene = null
	_show_offers()


func _show_offers() -> void:
	_selected_scene = null
	instruction_label.text = "Escolhe um dos 2 itens disponíveis"
	back_button.hide()
	_clear_item_grid()
	for item_scene in _offered_scenes:
		var button := _create_item_button(item_scene)
		button.pressed.connect(_select_offered_item.bind(item_scene))


func _select_offered_item(item_scene: PackedScene) -> void:
	_selected_scene = item_scene
	instruction_label.text = "Agora escolhe no inventário o item a substituir"
	back_button.show()
	_clear_item_grid()
	for index in _inventory_scenes.size():
		var owned_scene := _inventory_scenes[index]
		var button := _create_item_button(owned_scene)
		button.pressed.connect(_replace_item.bind(index))

	for _slot_index in range(
		_inventory_scenes.size(),
		Inventory.ITEMS_PER_INVENTORY
	):
		var open_slot_button := _create_open_slot_button()
		open_slot_button.pressed.connect(_add_to_open_slot)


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


func _create_open_slot_button() -> Button:
	var card := VBoxContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_grid.add_child(card)

	var label := Label.new()
	label.text = "Open slot"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(label)

	var button := Button.new()
	button.text = "+"
	button.custom_minimum_size = Vector2(175, 92)
	card.add_child(button)
	return button


func _create_item_button(item_scene: PackedScene) -> Button:
	var card := VBoxContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_grid.add_child(card)

	var label := Label.new()
	label.text = _get_item_name(item_scene)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(label)

	var button := Button.new()
	button.custom_minimum_size = Vector2(175, 92)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = true
	card.add_child(button)

	var item := item_scene.instantiate() as Item
	if item == null:
		push_error("ItemChangeMenu: item scene is not an Item.")
		return button
	button.icon = item.icon_texture
	item.free()
	return button


func _get_item_name(item_scene: PackedScene) -> String:
	return item_scene.resource_path.get_file().get_basename().replace("_", " ").capitalize()


func _clear_item_grid() -> void:
	for child in item_grid.get_children():
		item_grid.remove_child(child)
		child.queue_free()


func _on_skip_button_pressed() -> void:
	_return_to_level()
