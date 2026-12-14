extends Control

const LEVEL_SCENE_PATH: String = "res://src/menus/level_menu/level_menu.tscn"
const FADE_IN_DURATION: float = 1.0
const FADE_OUT_DURATION: float = 1.0
## Fade to black used when the cutscene is skipped.
const SKIP_FADE_DURATION: float = 0.5
## Time the screen stays black after the level loads, before it fades in.
const NEXT_SCENE_BLACK_HOLD: float = 0.2
## Fade in from black over the level.
const NEXT_SCENE_FADE_IN_DURATION: float = 1.0
## Pixels per second the paper scrolls upwards.
const PAPER_SCROLL_SPEED: float = 40.0
## Pixels per second the red background scrolls to the left (same as in the levels).
const BACKGROUND_SCROLL_SPEED: float = 200.0
## Aspect ratio the paper was laid out for (the project's 1280x720 viewport).
const DESIGN_ASPECT: float = 16.0 / 9.0
## Same scale used by the level background sprites.
const BACKGROUND_SCALE: Vector2 = Vector2(3.6, 2.6)
## How many dB the menu music is lowered during the cutscene.
const MUSIC_DUCK_DB: float = 30.0
## Characters per second for the typewriter effect of the dialogue.
const DIALOGUE_TYPE_SPEED: float = 25.0
## Extra weight (in characters) added to every line, so short lines still stay on screen long enough.
const DIALOGUE_LINE_MIN_WEIGHT: int = 40
## Seconds the text and its gradient take to appear and to disappear.
const DIALOGUE_FADE_DURATION: float = 0.6
## The protagonist's lines, shown in order while the paper scrolls.
## Each line gets screen time proportional to its length.
const DIALOGUE_LINES: PackedStringArray = [
	"Sir Leofric Ashworth... I remember that name.",
	"Four hundred years, and the sunrise took him in a single morning.",
	"So it is true. We can die.",
	"Well... it seems I finally have plans for tonight.",
]

@onready var background: TextureRect = $Background
@onready var paper: TextureRect = $Paper
@onready var fade: ColorRect = $Fade
@onready var dialogue: Control = $Dialogue
@onready var line_label: Label = $Dialogue/LineLabel

var _is_transitioning: bool = false
var _animation: Tween
var _dialogue_animation: Tween
var _background_offset: float = 0.0
var _music_original_volume_db: float = 0.0


func _ready() -> void:
	_music_original_volume_db = MenuMusic.volume_db

	get_viewport().size_changed.connect(_layout)
	_layout()
	_animate_cutscene()


func _process(delta: float) -> void:
	var tile_width := background.texture.get_width() * BACKGROUND_SCALE.x
	_background_offset = fmod(_background_offset + delta * BACKGROUND_SCROLL_SPEED, tile_width)
	background.position.x = -_background_offset


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_finish_cutscene()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_finish_cutscene()


func _layout() -> void:
	var screen_size := get_viewport_rect().size

	# Background: tiled noise, one extra tile wide so it can loop seamlessly.
	var tile_size := Vector2(background.texture.get_size())
	background.scale = BACKGROUND_SCALE
	background.size = Vector2(
		screen_size.x / BACKGROUND_SCALE.x + tile_size.x,
		screen_size.y / BACKGROUND_SCALE.y + 1.0
	)
	background.position.y = 0.0

	# Paper: as wide as a 16:9 screen of the same height (the full width on 16:9 or taller screens),
	# centered and keeping its aspect ratio, so wider screens show the same part of it with the red
	# background on the sides instead of zooming in.
	var paper_size := Vector2(paper.texture.get_size())
	var paper_width := minf(screen_size.x, screen_size.y * DESIGN_ASPECT)
	paper.size = Vector2(paper_width, paper_width * paper_size.y / paper_size.x)
	paper.position.x = (screen_size.x - paper_width) / 2.0


func _animate_cutscene() -> void:
	var screen_height := get_viewport_rect().size.y
	var start_y := 0.0
	var end_y := screen_height - paper.size.y
	var scroll_duration := (start_y - end_y) / PAPER_SCROLL_SPEED

	paper.position.y = start_y
	fade.color.a = 1.0

	_animation = create_tween()
	_animation.tween_property(fade, "color:a", 0.0, FADE_IN_DURATION)
	_animation.parallel().tween_property(MenuMusic, "volume_db", _music_original_volume_db - MUSIC_DUCK_DB, FADE_IN_DURATION)
	_animation.parallel().tween_property(paper, "position:y", end_y, scroll_duration)
	# Fade out while the paper is still moving, ending exactly when the page's bottom reaches the screen's bottom.
	var fade_out_delay := maxf(scroll_duration - FADE_OUT_DURATION, FADE_IN_DURATION)
	_animation.parallel().tween_property(fade, "color:a", 1.0, FADE_OUT_DURATION).set_delay(fade_out_delay)
	# The level music takes over from the menu music while the screen fades to black.
	_animation.parallel().tween_callback(_start_level_music).set_delay(fade_out_delay)
	_animation.tween_callback(_finish_cutscene)

	_animate_dialogue(FADE_IN_DURATION, fade_out_delay)


## Shows the dialogue lines one after another between [param start_time] and [param end_time]
## (seconds since the cutscene began), splitting the time by each line's length.
## The text and its gradient fade in at the start and fade out right before the end.
func _animate_dialogue(start_time: float, end_time: float) -> void:
	dialogue.modulate.a = 0.0
	line_label.text = ""
	if DIALOGUE_LINES.is_empty():
		return

	var total_weight := 0
	for line in DIALOGUE_LINES:
		total_weight += line.length() + DIALOGUE_LINE_MIN_WEIGHT
	var available_time := maxf(end_time - start_time - DIALOGUE_FADE_DURATION, 0.0)

	_dialogue_animation = create_tween()
	_dialogue_animation.tween_interval(maxf(start_time - DIALOGUE_FADE_DURATION, 0.0))
	_dialogue_animation.tween_property(dialogue, "modulate:a", 1.0, DIALOGUE_FADE_DURATION)
	for line in DIALOGUE_LINES:
		var line_time := available_time * float(line.length() + DIALOGUE_LINE_MIN_WEIGHT) / float(total_weight)
		var type_time := minf(line.length() / DIALOGUE_TYPE_SPEED, line_time * 0.6)
		_dialogue_animation.tween_callback(_show_line.bind(line))
		_dialogue_animation.tween_property(line_label, "visible_ratio", 1.0, type_time)
		_dialogue_animation.tween_interval(line_time - type_time)
	_dialogue_animation.tween_property(dialogue, "modulate:a", 0.0, DIALOGUE_FADE_DURATION)


func _show_line(line: String) -> void:
	line_label.text = line
	line_label.visible_ratio = 0.0


## Called when the cutscene ends or is skipped. If the screen is not black yet (skip),
## fades to black first so the change of scene never cuts abruptly.
func _finish_cutscene() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if _animation != null and _animation.is_running():
		_animation.kill()
	if _dialogue_animation != null and _dialogue_animation.is_running():
		_dialogue_animation.kill()
	_start_level_music()

	if fade.color.a < 1.0:
		var skip_fade := create_tween()
		skip_fade.tween_property(fade, "color:a", 1.0, SKIP_FADE_DURATION * (1.0 - fade.color.a))
		skip_fade.tween_callback(_open_level)
	else:
		_open_level()


## Cross-fades from the menu music into the level music. It lasts until the level has faded in,
## and the autoload keeps it going after this scene is freed. Does nothing if it already started.
func _start_level_music() -> void:
	LevelMusic.start(FADE_OUT_DURATION + NEXT_SCENE_BLACK_HOLD + NEXT_SCENE_FADE_IN_DURATION)


func _open_level() -> void:
	# Must be created before changing scene: afterwards this node is no longer in the tree.
	var overlay := _create_next_scene_fade()
	var error := get_tree().change_scene_to_file(LEVEL_SCENE_PATH)
	if error != OK:
		overlay.queue_free()
		_is_transitioning = false
		push_error("FirstCutscene: could not open the level (error %d)." % error)


## Adds a black overlay to the root (so it survives the scene change) that fades out over the level.
func _create_next_scene_fade() -> CanvasLayer:
	var overlay := CanvasLayer.new()
	overlay.layer = 128
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(black)
	get_tree().root.add_child(overlay)

	var tween := overlay.create_tween()
	tween.tween_interval(NEXT_SCENE_BLACK_HOLD)
	tween.tween_property(black, "color:a", 0.0, NEXT_SCENE_FADE_IN_DURATION)
	tween.tween_callback(overlay.queue_free)
	return overlay
