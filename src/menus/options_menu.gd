class_name OptionsMenu extends CenterContainer

@onready var settings_overlay: Control = $SettingsOverlay

signal resumed
signal gave_up

## 0 if its the only menu, 1 if it has a submenu open
var menu_level: int = 0

func open() -> void:
	menu_level = 0
	show()
	settings_overlay.hide()

func close() -> void:
	if menu_level == 1:
		settings_overlay.hide()
		menu_level = 0
	elif menu_level == 0:
		hide()

func _on_resume_button_pressed() -> void:
	resumed.emit()

func _on_give_up_button_pressed() -> void:
	gave_up.emit()

func _on_settings_button_pressed() -> void:
	menu_level = 1
	settings_overlay.show()

func _on_settings_overlay_closed() -> void:
	menu_level = 0
	settings_overlay.hide()
