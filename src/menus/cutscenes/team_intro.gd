extends Control

const MAIN_MENU_SCENE: PackedScene = preload("res://src/menus/main_menu/main_menu.tscn")
const FADE_IN_DURATION: float = 1.0
const FADE_OUT_DURATION: float = 1.0
const SILENT_HOLD_DURATION: float = 0.4

@onready var team_logo: TextureRect = $TeamLogo
@onready var intro_audio: AudioStreamPlayer = $IntroAudio

var _is_transitioning: bool = false
var _animation: Tween


func _ready() -> void:
	team_logo.modulate.a = 0.0
	intro_audio.play()
	_animate_intro()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_finish_intro()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_finish_intro()


func _animate_intro() -> void:
	var audio_duration := intro_audio.stream.get_length()
	var total_duration := maxf(audio_duration, FADE_IN_DURATION + FADE_OUT_DURATION)
	var hold_duration := total_duration - FADE_IN_DURATION - FADE_OUT_DURATION

	_animation = create_tween()
	_animation.tween_property(team_logo, "modulate:a", 1.0, FADE_IN_DURATION)
	_animation.tween_interval(hold_duration)
	_animation.tween_property(team_logo, "modulate:a", 0.0, FADE_OUT_DURATION)
	_animation.tween_interval(SILENT_HOLD_DURATION)
	_animation.tween_callback(_finish_intro)


func _finish_intro() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if _animation != null and _animation.is_running():
		_animation.kill()

	var error := get_tree().change_scene_to_packed(MAIN_MENU_SCENE)
	if error != OK:
		_is_transitioning = false
		push_error("TeamIntro: could not open the main menu (error %d)." % error)
		return
	if not MenuMusic.playing:
		MenuMusic.play()
