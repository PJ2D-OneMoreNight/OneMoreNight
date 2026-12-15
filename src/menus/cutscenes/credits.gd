extends Control
## End credits: the names roll up the screen over the menu music, then the team logo shows up and the
## game goes back to the main menu. Esc or a click skips them.

const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu/main_menu.tscn"
const TEAM_LOGO: Texture2D = preload("res://assets/team/team_logo.png")

const FADE_IN_DURATION: float = 1.0
const FADE_OUT_DURATION: float = 1.0
## Fade to black used when the credits are skipped.
const SKIP_FADE_DURATION: float = 0.5
## Pixels per second the credits roll upwards.
const SCROLL_SPEED: float = 60.0
## Seconds the last part (the team logo) stays centered on screen before the fade out.
const END_HOLD_DURATION: float = 3.0

const HEADING_COLOR: Color = Color(1.0, 0.8, 0.45)
const TITLE_FONT_SIZE: int = 64
const HEADING_FONT_SIZE: int = 24
const NAME_FONT_SIZE: int = 34
const NOTE_FONT_SIZE: int = 22
const SECTION_SPACING: int = 40
## Names of the same section are shown side by side, this many per line.
const NAMES_PER_LINE: int = 3
const NAME_SEPARATOR: String = "   •   "
const TEAM_NAME: String = "MADGG"

## Who made the game, taken from the project's history. Each entry is a heading and its names.
const SECTIONS: Array = [
	["Game Design", ["Gonçalo Floro", "António Santos", "Duarte Olindo", "Milena Faro", "Gonçalo Oliveira"]],
	["Storyline", ["Gonçalo Oliveira"]],
	["Programming", ["Gonçalo Floro", "António Santos", "Gonçalo Oliveira"]],
	["Music & Sound Design", ["Gonçalo Floro"]],
	["Item Art & Animation", ["Duarte Olindo"]],
	["Environment, Character & UI Art", ["Milena Faro"]],
	["Fonts & Menu Art", ["Gonçalo Oliveira","Milena Faro"]],
	["Additional Art", ["António Santos", "Gonçalo Floro"]],
]
## Tools and resources made by others, shown after the team in a smaller size.
const THIRD_PARTY_SECTIONS: Array = [
	["Made With", ["Godot Engine", "Godot Rapier Physics by Fabrice Cipolla, Sp3ctralCat and Dragos Daian"]],
	["Fonts", ["Bespoke Sans", "Zen Kaku Gothic New"]],
]

@onready var roll: VBoxContainer = $Roll
@onready var fade: ColorRect = $Fade

var _is_transitioning: bool = false
var _animation: Tween
## The team logo at the end of the roll. The roll stops once it is centered on screen.
var _logo: Control


func _ready() -> void:
	if not MenuMusic.playing:
		MenuMusic.play()
	_build_roll()
	fade.color.a = 1.0
	# Wait for the containers to size the roll before reading its height.
	await get_tree().process_frame
	_animate_credits()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish_credits()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_finish_credits()


func _build_roll() -> void:
	_add_label("One More Night", TITLE_FONT_SIZE, Color.WHITE)
	_add_label("Made by " + TEAM_NAME, NAME_FONT_SIZE, HEADING_COLOR)
	_add_spacer(SECTION_SPACING * 2)
	for section in SECTIONS:
		_add_section(section[0], section[1], NAME_FONT_SIZE)
	_add_spacer(SECTION_SPACING)
	for section in THIRD_PARTY_SECTIONS:
		_add_section(section[0], section[1], NOTE_FONT_SIZE)
	_add_spacer(SECTION_SPACING)
	_add_label("Thank you for playing!", NAME_FONT_SIZE, Color.WHITE)
	_add_spacer(SECTION_SPACING * 2)

	var logo := TextureRect.new()
	logo.texture = TEAM_LOGO
	logo.custom_minimum_size = Vector2(480, 270)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll.add_child(logo)
	_logo = logo


func _add_section(heading: String, names: Array, name_size: int) -> void:
	_add_label(heading.to_upper(), HEADING_FONT_SIZE, HEADING_COLOR)
	# Up to NAMES_PER_LINE names share a line, so the roll stays short.
	for start in range(0, names.size(), NAMES_PER_LINE):
		var line := PackedStringArray(names.slice(start, start + NAMES_PER_LINE))
		_add_label(NAME_SEPARATOR.join(line), name_size, Color.WHITE)
	_add_spacer(SECTION_SPACING)


func _add_label(text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll.add_child(label)


func _add_spacer(height: int) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll.add_child(spacer)


## Fades in, rolls the credits from below the screen until the logo is centered, holds it, then fades out.
func _animate_credits() -> void:
	var screen_height := get_viewport_rect().size.y
	roll.position.y = screen_height
	var logo_center := _logo.position.y + _logo.size.y / 2.0
	var end_y := screen_height / 2.0 - logo_center
	var duration := (roll.position.y - end_y) / SCROLL_SPEED

	_animation = create_tween()
	_animation.tween_property(fade, "color:a", 0.0, FADE_IN_DURATION)
	_animation.parallel().tween_property(roll, "position:y", end_y, duration)
	_animation.tween_interval(END_HOLD_DURATION)
	_animation.tween_property(fade, "color:a", 1.0, FADE_OUT_DURATION)
	_animation.tween_callback(_open_main_menu)


## Called when the credits end or are skipped. If the screen is not black yet (skip),
## fades to black first so the change of scene never cuts abruptly.
func _finish_credits() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if _animation != null and _animation.is_running():
		_animation.kill()
	var skip_fade := create_tween()
	skip_fade.tween_property(fade, "color:a", 1.0, SKIP_FADE_DURATION * (1.0 - fade.color.a))
	skip_fade.tween_callback(_open_main_menu)


func _open_main_menu() -> void:
	_is_transitioning = true
	var error := get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
	if error != OK:
		_is_transitioning = false
		push_error("Credits: could not open the main menu (error %d)." % error)
