class_name ItemChangeMenu
extends Control

const CHOICES_PER_ROUND: int = 2
const LEVEL_SCENE_PATH: String = "res://src/levels/level.tscn"

@onready var instruction_label: Label = $CenterContainer/Panel/Margin/VBox/Instruction
@onready var item_grid: GridContainer = $CenterContainer/Panel/Margin/VBox/ItemGrid
@onready var back_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/BackButton

var _all_item_scenes: Array[PackedScene] = []
var _offered_scenes: Array[PackedScene] = []
var _selected_scene: PackedScene
var _inventory_scenes: Array[PackedScene] = []


func _ready() -> void:
	back_button.pressed.connect(_show_offers)
	_all_item_scenes = ItemsManager.item_change_scenes.duplicate()
	_inventory_scenes = ItemsManager.item_scenes.duplicate()

	if _all_item_scenes.size() < CHOICES_PER_ROUND:
		push_error("ItemChangeMenu: at least two unique item scenes are required.")
		return

	_offered_scenes.clear()
	for item_scene in _all_item_scenes:
		if not _inventory_scenes.has(item_scene):
			_offered_scenes.append(item_scene)

	if _offered_scenes.size() < CHOICES_PER_ROUND:
		push_error("ItemChangeMenu: at least two items not already in the inventory are required.")
		return

	_offered_scenes.shuffle()
	_offered_scenes.resize(CHOICES_PER_ROUND)
	_selected_scene = null
	_show_offers()


func _show_offers() -> void:
	_selected_scene = null
	instruction_label.text = "Escolhe um dos 2 itens disponíveis"
	back_button.hide()
	_clear_item_grid()
	for item_scene in _all_item_scenes:
		if _inventory_scenes.has(item_scene):
			continue
		var button := _create_item_button(item_scene)
		var is_offered := _offered_scenes.has(item_scene)
		button.disabled = not is_offered
		if not is_offered:
			button.tooltip_text = "Indisponível nesta escolha"
		else:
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


func _replace_item(inventory_index: int) -> void:
	if inventory_index < 0 or inventory_index >= ItemsManager.item_scenes.size():
		push_error("ItemChangeMenu: selected inventory item is no longer available.")
		return
	if _selected_scene == null or ItemsManager.item_scenes.has(_selected_scene):
		push_error("ItemChangeMenu: selected replacement item is invalid.")
		return

	ItemsManager.item_scenes[inventory_index] = _selected_scene
	var error := get_tree().change_scene_to_file(LEVEL_SCENE_PATH)
	if error != OK:
		push_error("ItemChangeMenu: could not return to the level (error %d)." % error)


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
