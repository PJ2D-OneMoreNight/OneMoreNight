class_name ItemChangeMenu
extends Control

signal closed
signal item_replaced(spawner: ItemSpawner)

const CHOICES_PER_ROUND: int = 2

@onready var instruction_label: Label = $CenterContainer/Panel/Margin/VBox/Instruction
@onready var item_grid: GridContainer = $CenterContainer/Panel/Margin/VBox/ItemGrid
@onready var back_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/BackButton
@onready var cancel_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/CancelButton

var _inventory: Inventory
var _all_item_scenes: Array[PackedScene] = []
var _offered_scenes: Array[PackedScene] = []
var _selected_scene: PackedScene


func _ready() -> void:
	hide()
	back_button.pressed.connect(_show_offers)
	cancel_button.pressed.connect(_close)


func open_for_inventory(inventory: Inventory, all_item_scenes: Array[PackedScene]) -> bool:
	if inventory == null:
		push_error("ItemChangeMenu: inventory is not assigned.")
		return false

	_inventory = inventory
	_all_item_scenes.clear()
	for item_scene in all_item_scenes:
		if item_scene != null and not _all_item_scenes.has(item_scene):
			_all_item_scenes.append(item_scene)

	if _all_item_scenes.size() < CHOICES_PER_ROUND:
		push_error("ItemChangeMenu: at least two unique item scenes are required.")
		return false

	_offered_scenes.clear()
	for item_scene in _all_item_scenes:
		var is_owned := false
		for spawner in _inventory.get_item_spawners():
			if spawner.item_scene == item_scene:
				is_owned = true
				break
		if not is_owned:
			_offered_scenes.append(item_scene)

	if _offered_scenes.size() < CHOICES_PER_ROUND:
		push_error("ItemChangeMenu: at least two items not already in the inventory are required.")
		return false

	_offered_scenes.shuffle()
	_offered_scenes.resize(CHOICES_PER_ROUND)
	_selected_scene = null
	_show_offers()
	show()
	return true


func _show_offers() -> void:
	_selected_scene = null
	instruction_label.text = "Escolhe um dos 2 itens disponíveis"
	back_button.hide()
	_clear_item_grid()
	for item_scene in _all_item_scenes:
		var button := _create_item_button(item_scene)
		button.disabled = not _offered_scenes.has(item_scene)
		button.pressed.connect(_select_offered_item.bind(item_scene))
		item_grid.add_child(button)


func _select_offered_item(item_scene: PackedScene) -> void:
	_selected_scene = item_scene
	instruction_label.text = "Agora escolhe no inventário o item a substituir"
	back_button.show()
	_clear_item_grid()
	for spawner in _inventory.get_item_spawners():
		var button := _create_item_button(spawner.item_scene)
		button.text = "Substituir " + _get_item_name(spawner.item_scene)
		button.pressed.connect(_replace_item.bind(spawner))
		item_grid.add_child(button)


func _replace_item(old_spawner: ItemSpawner) -> void:
	var new_spawner := _inventory.replace_item(old_spawner, _selected_scene)
	if new_spawner == null:
		return
	item_replaced.emit(new_spawner)
	_close()


func _create_item_button(item_scene: PackedScene) -> Button:
	var button := Button.new()
	button.text = _get_item_name(item_scene)
	button.custom_minimum_size = Vector2(175, 92)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = true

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


func _close() -> void:
	hide()
	closed.emit()
