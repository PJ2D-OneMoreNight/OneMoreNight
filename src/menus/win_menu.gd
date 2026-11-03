extends Control

const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu.tscn"


func _ready() -> void:
	$CenterContainer/Panel/Margin/VBox/BackButton.pressed.connect(_return_to_main_menu)


func _return_to_main_menu() -> void:
	var error := get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
	if error != OK:
		push_error("WinMenu: could not return to the main menu (error %d)." % error)
