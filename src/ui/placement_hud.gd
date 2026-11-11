class_name PlacementHUD extends MarginContainer

@onready var inventory: Inventory = $VBoxContainer/Inventory

signal opened_settings
signal started
signal cleared_grid

func _ready() -> void:
	inventory.start_button.pressed.connect(started.emit)
	inventory.clear_grid_button.pressed.connect(cleared_grid.emit)

func get_inventory() -> Inventory:
	return inventory

func clear_grid_button_disable(disable: bool) -> void:
	inventory.clear_grid_button.disabled = disable

func start_button_disable(disable: bool) -> void:
	inventory.start_button.disabled = disable

func _on_settings_button_pressed() -> void:
	opened_settings.emit()
