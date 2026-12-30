class_name PlacementHUD extends MarginContainer

@onready var inventory: Inventory = $VBoxContainer/Inventory
@onready var settings_button: Button = $VBoxContainer/MarginContainer/SettingsButton

signal opened_options
signal started
signal cleared_grid

func _ready() -> void:
	inventory.start_button.pressed.connect(started.emit)
	inventory.clear_grid_button.pressed.connect(cleared_grid.emit)

func enable() -> void:
	inventory.enable()

func disable() -> void:
	inventory.disable()

func get_inventory() -> Inventory:
	return inventory

func clear_grid_button_disable(val: bool) -> void:
	inventory.clear_grid_button.disabled = val

func start_button_disable(val: bool) -> void:
	inventory.start_button.disabled = val

func _on_settings_button_pressed() -> void:
	opened_options.emit()
