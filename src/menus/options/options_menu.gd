class_name OptionsMenu extends ColorRect

@onready var settings_overlay: Control = $SettingsOverlay
@onready var give_up_button: Button = $PanelContainer/MarginContainer/VBoxContainer/VBoxContainer/GiveUpButton

signal resumed
signal gave_up
## Emitted instead of [signal gave_up] in an endless run: the player ends it and keeps the score.
signal quit

## 0 if its the only menu, 1 if it has a submenu open
var menu_level: int = 0

func open() -> void:
	menu_level = 0
	# The game was already won before an endless run, so leaving it is quitting, not giving up.
	give_up_button.text = "Quit" if LevelManager.is_endless else "Give up"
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
	if LevelManager.is_endless:
		quit.emit()
	else:
		gave_up.emit()

func _on_settings_button_pressed() -> void:
	menu_level = 1
	settings_overlay.show()

func _on_settings_overlay_closed() -> void:
	menu_level = 0
	settings_overlay.hide()
