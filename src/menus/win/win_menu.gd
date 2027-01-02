extends Control

const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu/main_menu.tscn"
const LEVEL_MENU_SCENE_PATH: String = "res://src/menus/level_menu/level_menu.tscn"

@onready var back_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/BackButton
@onready var continue_button: Button = $CenterContainer/Panel/Margin/VBox/Actions/ContinueButton
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel
@onready var tutorial_coach: TutorialCoach = $TutorialCoach


func _ready() -> void:
	score_label.text = "Score: %.1f" % DamageManager.score
	# Score and blood are kept, so the run can still continue as an endless run.
	DamageManager.save_highscore()
	AchievementManager.unlock(AchievementManager.GAME_COMPLETED_ID)
	_play_first_win_tutorial()


## First time winning: the run does not have to end here.
func _play_first_win_tutorial() -> void:
	if TutorialManager.is_seen(TutorialManager.FIRST_WIN):
		return
	tutorial_coach.begin()
	await tutorial_coach.explain(
		"Every room of my own house, and I'm still standing. Is that really all it can do to me?\n\n"
			+ TutorialCoach.hint(
				"Press [b]Continue[/b] to go on through random rooms with your traps and score. "
				+ "The targets keep getting higher: how much can you take?"
			),
		func() -> Array[Rect2]: return [TutorialCoach.get_control_rect(continue_button)],
		true
	)
	tutorial_coach.end()
	TutorialManager.mark_seen(TutorialManager.FIRST_WIN)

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
