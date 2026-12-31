class_name TutorialCoach
extends CanvasLayer
## Interactive tutorial shown on top of the game: highlights parts of the screen and explains them in
## a bubble, one step at a time. The scene that owns it writes the tutorial as a sequence of awaits:
## [codeblock]
## coach.begin()
## var go_on: bool = await coach.explain("This is you.", get_player_rects)
## if go_on:
##     await coach.wait_for("Place a trap.", get_shelf_rects, has_placed_trap)
## coach.end()
## [/codeblock]
## The bubbles are Eadgyth's own thoughts, as the player [i]is[/i] her. What to do is said apart from
## them, in a [method hint].
## The settings stay within reach during the whole tutorial, see [member get_settings_rects].
## The rects are given as Callables returning an Array[Rect2] in viewport coordinates. They are read
## every frame, so the highlight follows its target when it moves or the window is resized. The bubble
## does not: it stays still during the whole step, so it can be read.

## Emitted when the step on screen ends. [param go_on] is false if the player skipped the tutorial.
signal _step_finished(go_on: bool)

## Must match the size of the `holes` array in tutorial_spotlight.gdshader.
const MAX_HIGHLIGHTS: int = 8
const HINT_COLOR: String = "#bfb8ae"
## Colour of the words in bold of a [method hint].
const HINT_BOLD_COLOR: String = "#ece7df"
const HINT_FONT: String = "res://assets/fonts/ZenKakuGothicNew-Medium.ttf"
const HINT_FONT_SIZE: int = 17
const DIM_ALPHA: float = 0.7
const FADE_DURATION: float = 0.2
## Seconds a bubble stays before a click can skip it, so a double click does not skip two.
const MIN_BUBBLE_TIME: float = 0.3
const PLACING_FRAMES: int = 3
## Seconds a finger can stay on an area the player is looking at and still count as a tap. Longer is a
## long-press, which shows what is there.
const MAX_TAP_TIME: float = 0.3
const HIGHLIGHT_PADDING: float = 6.0
## Space between the bubble and what it explains, and between the bubble and the screen borders.
const BUBBLE_GAP: float = 24.0
const SCREEN_MARGIN: float = 16.0

@onready var blocker: TutorialBlocker = $Blocker
@onready var spotlight: ColorRect = $Blocker/Spotlight
@onready var bubble: PanelContainer = $Bubble
@onready var text_label: RichTextLabel = $Bubble/VBox/Text
@onready var click_hint: Label = $Bubble/VBox/ClickHint
@onready var skip_button: HoldButton = $SkipButton

## Returns the settings buttons on screen: they can always be clicked, and are not dimmed.
var get_settings_rects: Callable = Callable()
## While true (the settings are open) the tutorial is hidden and waits.
var suspended: bool = false:
	set(value):
		suspended = value
		visible = _running and not suspended

## True from [method begin] to [method end].
var _running: bool = false
var _highlights: Callable = Callable()
var _usable: Callable = Callable()
## Condition that ends the current step. Invalid when the step ends with a click.
var _done: Callable = Callable()
var _step_active: bool = false
var _step_time: float = 0.0
## Value of [member _step_time] when an area the player can look at was pressed, or -1.
var _press_time: float = -1.0
## Frames left in which the bubble can still be placed: the layout of a menu that has just opened
## takes a couple of them to settle.
var _placing_frames: int = 0
## Sizes of the screen and of the bubble when it was placed. It is only placed again if they change.
var _placed_sizes: Array[Vector2] = []
## True while this tutorial is what keeps the game paused.
var _paused_game: bool = false
var _tween: Tween


func _ready() -> void:
	hide()
	blocker.gui_input.connect(_on_click_area_input)
	bubble.gui_input.connect(_on_click_area_input)
	skip_button.held.connect(_finish_step.bind(false))


func _exit_tree() -> void:
	_resume_game()


## Shows the tutorial. With [param pause_game] the game stays paused until [method end].
func begin(pause_game: bool = false) -> void:
	if pause_game:
		_paused_game = true
		get_tree().paused = true
	bubble.modulate.a = 0.0
	_set_dim(0.0)
	_running = true
	visible = not suspended


func end() -> void:
	_step_active = false
	_running = false
	hide()
	_resume_game()


## Whether the game is paused because of the tutorial, so closing the settings must not resume it.
func is_pausing_game() -> bool:
	return _paused_game


## Changes the text of the bubble on screen.
func set_text(text: String) -> void:
	text_label.text = text


## Explains [param highlights] until the player clicks anywhere. The screen is dimmed and blocked,
## unless [param usable] gives areas the player can look at meanwhile, by hovering or long-pressing them.
## On the [param last] step there is nothing left to skip, so the skip button is hidden.
## Returns false if the player skipped the tutorial.
func explain(text: String, highlights: Callable, last: bool = false, usable: Callable = Callable()) -> bool:
	skip_button.visible = not last
	return await _run_step(text, highlights, usable, Callable(), true)


## Asks the player to do something, and waits until [param done] returns true. Only the areas given by
## [param usable] can be clicked, or the whole screen without it.
## Returns false if the player skipped the tutorial.
func wait_for(text: String, highlights: Callable, done: Callable, usable: Callable = Callable()) -> bool:
	skip_button.show()
	return await _run_step(text, highlights, usable, done, usable.is_valid())


## Whether [param event] is a click that must not reach the game. For scripts that read the clicks in
## _input(), which runs before the interface gets to stop them.
func is_blocking(event: InputEvent) -> bool:
	if not visible or not event is InputEventMouseButton or not event.is_pressed():
		return false
	var point: Vector2 = (event as InputEventMouseButton).position
	return (
		blocker._has_point(point)
		or bubble.get_global_rect().has_point(point)
		or (skip_button.visible and skip_button.get_global_rect().has_point(point))
	)


## Text telling the player what to do: smaller, greyer and in the font of the interface, so that
## Eadgyth's thoughts stand out from it.
static func hint(text: String) -> String:
	var emphasized := text.replace("[b]", "[color=%s]" % HINT_BOLD_COLOR).replace("[/b]", "[/color]")
	return "[font=%s][font_size=%d][color=%s]%s[/color][/font_size][/font]" % [
		HINT_FONT, HINT_FONT_SIZE, HINT_COLOR, emphasized
	]


## Where [param control] is on screen, in viewport coordinates.
static func get_control_rect(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# Same as a click, for those playing with the keyboard.
	if _step_active and not _done.is_valid() and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_skip_bubble()
	elif _step_active and not _done.is_valid() and event is InputEventMouseButton:
		_check_usable_click(event as InputEventMouseButton)


## The blocker lets the usable areas through, so the clicks on them that skip the bubble are found here.
func _check_usable_click(click: InputEventMouseButton) -> void:
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		var is_usable := _get_rects(_usable).any(func(rect: Rect2) -> bool: return rect.has_point(click.position))
		_press_time = _step_time if is_usable else -1.0
		return
	if _press_time < 0.0:
		return
	var held_time := _step_time - _press_time
	_press_time = -1.0
	var is_touch := click.device == InputEvent.DEVICE_ID_EMULATION
	if not is_touch or held_time <= MAX_TAP_TIME:
		_skip_bubble()


func _process(delta: float) -> void:
	if not _step_active or suspended:
		return
	_step_time += delta
	if _done.is_valid() and _done.call():
		_finish_step(true)
		return
	_update_layout()


func _run_step(text: String, highlights: Callable, usable: Callable, done: Callable, blocking: bool) -> bool:
	_highlights = highlights
	_usable = usable
	_done = done
	text_label.text = text
	click_hint.visible = not done.is_valid()
	blocker.blocking = blocking
	# The keyboard must not press a button hidden behind the tutorial either.
	get_viewport().gui_release_focus()

	_step_active = true
	_step_time = 0.0
	_press_time = -1.0
	_placing_frames = PLACING_FRAMES
	_update_layout()
	bubble.modulate.a = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(bubble, "modulate:a", 1.0, FADE_DURATION)
	var current_dim: float = spotlight.get_instance_shader_parameter(&"dim_alpha")
	# Nothing is dimmed while the player has something to try out.
	var dim := 0.0 if done.is_valid() or usable.is_valid() else DIM_ALPHA
	_tween.tween_method(_set_dim, current_dim, dim, FADE_DURATION)

	var go_on: bool = await _step_finished
	return go_on


func _on_click_area_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_skip_bubble()


## Goes on to the next step, unless this one is waiting for the player to do something.
func _skip_bubble() -> void:
	if not _step_active or _done.is_valid() or _step_time < MIN_BUBBLE_TIME:
		return
	UiSound.play_click()
	_finish_step(true)


func _finish_step(go_on: bool) -> void:
	if not _step_active:
		return
	_step_active = false
	_step_finished.emit(go_on)


func _resume_game() -> void:
	if not _paused_game:
		return
	_paused_game = false
	get_tree().paused = false


func _set_dim(alpha: float) -> void:
	spotlight.set_instance_shader_parameter(&"dim_alpha", alpha)


func _get_rects(source: Callable) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if source.is_valid():
		rects.assign(source.call())
	return rects


func _update_layout() -> void:
	var rects := _get_rects(_highlights)
	var settings_rects := _get_rects(get_settings_rects)
	blocker.usable_rects = _get_rects(_usable) + settings_rects

	var holes := PackedVector4Array()
	for rect: Rect2 in rects.slice(0, MAX_HIGHLIGHTS - settings_rects.size()):
		var hole := rect.grow(HIGHLIGHT_PADDING)
		holes.append(Vector4(hole.position.x, hole.position.y, hole.size.x, hole.size.y))
	var outlined_count := holes.size()
	for rect in settings_rects:
		holes.append(Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	var hole_count := holes.size()
	holes.resize(MAX_HIGHLIGHTS) # array uniform needs its full length
	var spotlight_material := spotlight.material as ShaderMaterial
	spotlight_material.set_shader_parameter(&"holes", holes)
	spotlight_material.set_shader_parameter(&"hole_count", hole_count)
	spotlight_material.set_shader_parameter(&"outlined_count", outlined_count)
	spotlight_material.set_shader_parameter(&"screen_size", spotlight.size)

	bubble.size = bubble.get_combined_minimum_size()
	var sizes: Array[Vector2] = [blocker.size, bubble.size]
	if _placing_frames > 0 or sizes != _placed_sizes:
		_placing_frames -= 1
		_placed_sizes = sizes
		bubble.position = _get_bubble_position(rects)


## Puts the bubble next to the highlighted area, on the first side where it fits.
func _get_bubble_position(rects: Array[Rect2]) -> Vector2:
	var screen := blocker.get_rect().grow(-SCREEN_MARGIN)
	var size := bubble.size
	# Out of the way of the player, who is trying something out in the room.
	if _usable.is_valid():
		return screen.position
	if rects.is_empty():
		return screen.get_center() - size * 0.5
	var target := rects[0]
	for rect in rects:
		target = target.merge(rect)

	var centered := target.get_center() - size * 0.5
	var options: Array[Vector2] = [
		Vector2(target.position.x - size.x - BUBBLE_GAP, centered.y),
		Vector2(centered.x, target.end.y + BUBBLE_GAP),
		Vector2(target.end.x + BUBBLE_GAP, centered.y),
		Vector2(centered.x, target.position.y - size.y - BUBBLE_GAP),
	]
	for option in options:
		var clamped := option.clamp(screen.position, screen.end - size)
		var rect := Rect2(clamped, size)
		var covers_skip := skip_button.visible and rect.intersects(skip_button.get_global_rect())
		if not covers_skip and not rect.intersects(target):
			return clamped
	return screen.get_center() - size * 0.5
