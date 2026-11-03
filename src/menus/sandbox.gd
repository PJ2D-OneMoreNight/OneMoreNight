extends Node2D

const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu.tscn"

@onready var level_menu: LevelMenu = $LevelMenu
@onready var back_button: Button = $HUD/BackButton


func _ready() -> void:
	level_menu.score_label.hide()
	back_button.pressed.connect(_return_to_main_menu)


func _return_to_main_menu() -> void:
	var error := get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
	if error != OK:
		push_error("Sandbox: could not return to the main menu (error %d)." % error)
