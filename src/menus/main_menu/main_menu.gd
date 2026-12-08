extends Control

const FIRST_CUTSCENE_SCENE_PATH: String = "res://src/menus/cutscenes/first_cutscene.tscn"
const SANDBOX_SCENE_PATH: String = "res://src/menus/sandbox/sandbox.tscn"
const MAX_LEADERBOARD_ENTRIES: int = 5

@onready var highscores_overlay: Control = $HighscoresOverlay
@onready var settings_overlay: SettingsOverlay = $SettingsOverlay
@onready var highscores_button: Button = $Actions/HighscoresButton
@onready var settings_button: Button = $SettingsButton
@onready var achievements_button: Button = $Actions/AchievementsButton
@onready var achievements_overlay: Control = $AchievementsOverlay
@onready var achievements_close_button: Button = $AchievementsOverlay/Panel/Margin/VBox/Header/CloseButton
@onready var highscores_close_button: Button = $HighscoresOverlay/Panel/Margin/VBox/Header/CloseButton
@onready var highscores_score_list: VBoxContainer = $HighscoresOverlay/Panel/Margin/VBox/ScoreList
@onready var start_button: Button = $Actions/StartButton
@onready var sandbox_button: Button = $Actions/SandboxButton
@onready var tutorial_button: Button = $Actions/TutorialButton
@onready var tutorial_overlay: TutorialOverlay = $TutorialOverlay
@onready var quit_button: Button = $Actions/QuitButton


func _ready() -> void:
	_populate_highscores()
	highscores_button.pressed.connect(_open_highscores)
	settings_button.pressed.connect(_open_settings)
	highscores_close_button.pressed.connect(highscores_overlay.hide)
	achievements_button.pressed.connect(achievements_overlay.show)
	achievements_close_button.pressed.connect(achievements_overlay.hide)
	start_button.pressed.connect(_open_level)
	sandbox_button.pressed.connect(_open_sandbox)
	tutorial_button.pressed.connect(tutorial_overlay.open)
	quit_button.pressed.connect(_quit_game)
	
	settings_overlay.closed.connect(settings_overlay.hide)


func _unhandled_input(event: InputEvent) -> void:
	# Esc closes the open overlay. Overlays opened from the main menu never stack,
	# so closing the topmost visible one is enough.
	if not event.is_action_pressed("ui_cancel"):
		return
	for overlay: Control in [settings_overlay, tutorial_overlay, achievements_overlay, highscores_overlay]:
		if overlay.visible:
			overlay.hide()
			get_viewport().set_input_as_handled()
			return


func _populate_highscores() -> void:
	var scores: Array[float] = DamageManager.highscores.duplicate()
	scores.sort_custom(func(a: float, b: float) -> bool: return a > b)

	if scores.is_empty():
		_add_highscore_entry(highscores_score_list, "No scores yet")
		return

	for index in range(mini(scores.size(), MAX_LEADERBOARD_ENTRIES)):
		_add_highscore_entry(highscores_score_list, "%d.  %.1f" % [index + 1, scores[index]])


func _add_highscore_entry(score_list: VBoxContainer, entry_text: String) -> void:
	var entry := Label.new()
	entry.text = entry_text
	entry.add_theme_font_size_override("font_size", 20)
	score_list.add_child(entry)


func _open_highscores() -> void:
	highscores_overlay.show()


func _open_settings() -> void:
	settings_overlay.show()


func _open_level() -> void:
	LevelManager.start_new_run()
	DamageManager.start_new_run()
	ItemsManager.randomize_inventory()
	_change_scene(FIRST_CUTSCENE_SCENE_PATH)


func _open_sandbox() -> void:
	LevelManager.start_new_run()
	DamageManager.start_new_run()
	_change_scene(SANDBOX_SCENE_PATH)


func _quit_game() -> void:
	get_tree().quit()


func _change_scene(scene_path: String) -> void:
	var error := get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("MainMenu: could not open %s (error %d)." % [scene_path, error])
