extends Control

const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu/main_menu.tscn"
const LEVEL_MENU_SCENE_PATH: String = "res://src/menus/level_menu/level_menu.tscn"

@onready var back_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/BackButton
@onready var continue_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/ContinueButton
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel


func _ready() -> void:
	score_label.text = "Score: %.1f" % DamageManager.score
	# Score and blood are kept, so the run can still continue as an endless run.
	DamageManager.save_highscore()
	AchievementManager.unlock(AchievementManager.GAME_COMPLETED_ID)

func return_to_main_menu() -> void:
	var error := get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
	if error != OK:
		push_error("WinMenu: could not return to the main menu (error %d)." % error)

func _on_continue_button_pressed() -> void:
	AchievementManager.unlock(AchievementManager.START_ENDLESS_ID)
	# Passing a level costs its threshold in blood. The last level is never "advanced" past,
	# so it is paid here, as continuing counts as moving on from it.
	DamageManager.pay_level_threshold(LevelManager.current_level_number)
	LevelManager.start_endless_run()
	var error := get_tree().change_scene_to_file(LEVEL_MENU_SCENE_PATH)
	if error != OK:
		push_error("WinMenu: could not continue the run (error %d)." % error)

func _on_back_button_pressed() -> void:
	return_to_main_menu()
