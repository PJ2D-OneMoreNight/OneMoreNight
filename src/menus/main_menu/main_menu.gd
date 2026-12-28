extends Control

const FIRST_CUTSCENE_SCENE_PATH: String = "res://src/menus/cutscenes/first_cutscene.tscn"
const SANDBOX_SCENE_PATH: String = "res://src/menus/sandbox/sandbox.tscn"
const CREDITS_SCENE_PATH: String = "res://src/menus/cutscenes/credits.tscn"

@onready var stats_overlay: StatsOverlay = $StatsOverlay
@onready var settings_overlay: SettingsOverlay = $SettingsOverlay
@onready var tutorial_overlay: TutorialOverlay = $TutorialOverlay

@onready var tutorial_button: Button = $Actions/TutorialButton
## Takes the room of the tutorial button above the others while it is hidden, so they keep their size.
@onready var tutorial_spacer: Control = $Actions/TutorialSpacer
@onready var quit_button: Button = $Actions/QuitButton

func _ready() -> void:
	settings_overlay.closed.connect(settings_overlay.hide)
	stats_overlay.closed.connect(stats_overlay.hide)
	tutorial_overlay.closed.connect(tutorial_overlay.hide)
	
	# The tutorial tells who Eadgyth is and what she is up to: a spoiler before the first game.
	tutorial_button.visible = TutorialManager.has_played()
	tutorial_spacer.visible = not tutorial_button.visible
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


func _open_credits() -> void:
	_change_scene(CREDITS_SCENE_PATH)


func _open_stats() -> void:
	stats_overlay.show()


func _open_tutorial() -> void:
	tutorial_overlay.open()
