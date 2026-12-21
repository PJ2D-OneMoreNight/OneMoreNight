extends Control

const FIRST_CUTSCENE_SCENE_PATH: String = "res://src/menus/cutscenes/first_cutscene.tscn"
const SANDBOX_SCENE_PATH: String = "res://src/menus/sandbox/sandbox.tscn"
const CREDITS_SCENE_PATH: String = "res://src/menus/cutscenes/credits.tscn"

@onready var stats_overlay: Control = $StatsOverlay
@onready var settings_overlay: SettingsOverlay = $SettingsOverlay
@onready var stats_button: Button = $Actions/StatsButton
@onready var credits_button: Button = $Actions/CreditsButton
@onready var settings_button: Button = $SettingsButton
@onready var start_button: Button = $Actions/StartButton
@onready var sandbox_button: Button = $Actions/SandboxButton
@onready var tutorial_button: Button = $Actions/TutorialButton
@onready var tutorial_overlay: TutorialOverlay = $TutorialOverlay
@onready var quit_button: Button = $Actions/QuitButton


func _ready() -> void:
	stats_button.pressed.connect(stats_overlay.show)
	credits_button.pressed.connect(_change_scene.bind(CREDITS_SCENE_PATH))
	settings_button.pressed.connect(_open_settings)
	start_button.pressed.connect(_open_level)
	sandbox_button.pressed.connect(_open_sandbox)
	tutorial_button.pressed.connect(tutorial_overlay.open)
	quit_button.pressed.connect(_quit_game)

	settings_overlay.closed.connect(settings_overlay.hide)
	
	if OS.get_name() in ["Android", "iOS", "Web"]:
		quit_button.hide()


func _unhandled_input(event: InputEvent) -> void:
	# Esc closes the open overlay. Overlays opened from the main menu never stack,
	# so closing the topmost visible one is enough.
	if not event.is_action_pressed("ui_cancel"):
		return
	for overlay: Control in [settings_overlay, tutorial_overlay, stats_overlay]:
		if overlay.visible:
			overlay.hide()
			get_viewport().set_input_as_handled()
			return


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
