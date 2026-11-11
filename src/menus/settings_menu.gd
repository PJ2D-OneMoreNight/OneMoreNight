class_name SettingsMenu extends CenterContainer

signal resumed
signal gave_up

func _on_resume_button_pressed() -> void:
	resumed.emit()

func _on_give_up_button_pressed() -> void:
	gave_up.emit()
