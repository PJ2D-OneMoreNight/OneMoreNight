extends Control

const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu/main_menu.tscn"

@onready var back_button: Button = $CenterContainer/Panel/Margin/VBox/BackButton
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel
@onready var title_label: Label = $CenterContainer/Panel/Margin/VBox/Title


func _ready() -> void:
	score_label.text = "Score: %.1f" % DamageManager.score
	# Every run that ends here (lost, or an endless run lost or quit) saves its score. An endless run
	# replaces the entry it saved on the win screen instead of adding a second one.
	DamageManager.save_highscore()
	if LevelManager.is_endless:
		# The game was already won, so the run is over rather than lost.
		title_label.text = "Run over"
		score_label.text = "Reached level %d\n%s" % [LevelManager.current_level_number, score_label.text]
	back_button.pressed.connect(_return_to_main_menu)


func _return_to_main_menu() -> void:
	var error := get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
	if error != OK:
		push_error("LoseMenu: could not return to the main menu (error %d)." % error)
