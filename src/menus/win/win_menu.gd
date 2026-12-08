extends Control

const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu/main_menu.tscn"

@onready var back_button: Button = $CenterContainer/Panel/Margin/VBox/BackButton
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel


func _ready() -> void:
	score_label.text = "Score: %.1f" % DamageManager.score
	DamageManager.finish_game()
	AchievementManager.unlock(AchievementManager.GAME_COMPLETED_ID)
	back_button.pressed.connect(_return_to_main_menu)


func _return_to_main_menu() -> void:
	var error := get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
	if error != OK:
		push_error("WinMenu: could not return to the main menu (error %d)." % error)
