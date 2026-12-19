class_name LevelAdvanceMenu
extends Control

## Area that the playable level occupies, in the 1280x720 design viewport.
## Previews are rendered at this size, so zooming a preview to this rect matches the real level.
## On screens with another aspect ratio use [method get_level_screen_rect] for its position on screen.
const LEVEL_RECT: Rect2 = Rect2(0.0, 0.0, 1000.0, 720.0)
const PREVIEW_CARD_SIZE: Vector2 = Vector2(250, 180)
const ZOOM_DURATION: float = 0.7
const CURRENT_COLOR: Color = Color(1.0, 0.8, 0.45)
const OTHER_COLOR: Color = Color(0.35, 0.3, 0.3)
const BAT_FLY_DURATION: float = 2.0
## The bat is tiny on the cards, so its smoke is made bigger than usual to read well.
const BAT_SMOKE_SCALE: float = Bat.SMOKE_SCALE * 2.0

## The cards on screen (a level and the one after it), keyed by level index:
## { "panel": PanelContainer, "preview": TextureRect, "state_label": Label,
##   "viewport": SubViewport (null for a snapshot), "player": Player (null if not shown in a viewport) }
var _cards: Dictionary[int, Dictionary] = {}
## Level index of the left card (the level the cards were built from).
var _first_card_index: int = -1
var _zoom_rect: TextureRect

## Emitted when the skippable step in progress ends, either by itself or by a click.
signal _step_finished
## Counts the skippable steps, so a step that was skipped can tell it is no longer the one running.
var _step_id: int = 0
## Called when the player clicks to skip the step in progress. Invalid while nothing can be skipped.
var _skip_step: Callable = Callable()
## True while the level music is off for the transit music.
var _level_music_out: bool = false
## True once the player clicked to skip ahead. The rest of the transition is skipped as well.
var _skipped: bool = false

## How many seconds before the transit music ends the next level starts zooming in.
## The default makes the zoom end together with the music.
@export var zoom_in_music_lead: float = ZOOM_DURATION + 0.4
## The level music and the transit music always cross-fade: one fades out while the other fades in,
## over the same time, so there is never a silent gap between them.
## Seconds of the cross-fade when the transit music starts.
@export var transit_fade_in_time: float = 0.8
## Seconds of the cross-fade at the end of the transit music, when nobody skips.
@export var transit_fade_out_time: float = 2.5
## Seconds of the cross-fade when the player skips ahead.
@export var skip_music_fade_time: float = 1.5

## Counts the times the transit music started, so a fade planned for an old one can tell.
var _transit_play_id: int = 0
## How loud the transit music is right now, from 0 (silent) to 1 (normal volume).
var _transit_loudness: float = 1.0
var _transit_fade: Tween

@onready var background: TextureRect = $Background
@onready var outer_margin: MarginContainer = $OuterMargin
@onready var title_label: Label = $OuterMargin/Panel/InnerMargin/VBoxContainer/VBox/Title
@onready var score_label: Label = $OuterMargin/Panel/InnerMargin/VBoxContainer/VBox/ScoreLabel
@onready var level_previews: HBoxContainer = $OuterMargin/Panel/InnerMargin/VBoxContainer/LevelPreviews
@onready var bat: Bat = $Bat
@onready var transit_music: AudioStreamPlayer = $TransitMusic
@onready var _transit_music_db: float = transit_music.volume_db

## Where the level is on screen (in viewport coordinates). The camera keeps the 1280x720 design
## area centered, so screens wider or taller than 16:9 show extra background around it and the
## level moves by half of that extra space.
static func get_level_screen_rect(viewport: Viewport) -> Rect2:
	var design_size := Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	var extra_space := viewport.get_visible_rect().size - design_size
	return Rect2(LEVEL_RECT.position + extra_space / 2.0, LEVEL_RECT.size)


## Builds the cards of the level currently selected in [LevelManager] and the next one, and shows the menu.
func open() -> void:
	_skipped = false
	_build_level_previews(LevelManager.current_level_index)
	_reset_visuals()
	show()
	show_current_level()


## Like [method open], but for leaving the level currently selected in [LevelManager] right away
## (the start of an endless run): the transit music starts as if the level had just been zoomed out of.
func open_for_departure() -> void:
	open()
	_play_transit_music()


## Updates the title, score and cards to the level currently selected in [LevelManager].
func show_current_level() -> void:
	var level_number := LevelManager.current_level_number
	title_label.text = "Level %d" % level_number
	score_label.text = "Total score: %.1f" % DamageManager.score
	_refresh_card_states()


## Zooms the current level's preview up to the size of the real level. The zoomed preview stays on
## screen afterwards so the caller can load the real level underneath it. Call [method close] after.
func zoom_in() -> void:
	var preview: TextureRect = _cards[LevelManager.current_level_index]["preview"]
	_zoom_rect = _create_zoom_rect(preview.texture, preview.get_global_rect())

	# The transit music normally plays to its end. If the player skipped ahead, it fades out instead.
	if not transit_music.playing:
		_stop_transit_music()
	elif _skipped:
		_fade_out_transit_music(skip_music_fade_time)
	else:
		_fade_out_transit_music_at_end()

	var tween := _create_zoom_tween()
	var level_rect := get_level_screen_rect(get_viewport())
	tween.tween_property(_zoom_rect, "global_position", level_rect.position, ZOOM_DURATION)
	tween.tween_property(_zoom_rect, "size", level_rect.size, ZOOM_DURATION)
	tween.tween_property(background, "modulate:a", 0.0, ZOOM_DURATION)
	tween.tween_property(outer_margin, "modulate:a", 0.0, ZOOM_DURATION)
	await tween.finished


## Shows the menu with the level currently selected in [LevelManager] on the left and the next one on
## the right, and shrinks [param snapshot] (a picture of the finished level, player included) into the left card.
func zoom_out(snapshot: Texture2D) -> void:
	_skipped = false
	_play_transit_music()
	background.modulate.a = 0.0
	outer_margin.modulate.a = 0.0
	var finished_index := LevelManager.current_level_index
	_build_level_previews(finished_index, snapshot)
	var preview: TextureRect = _cards[finished_index]["preview"]
	# The zoomed snapshot lands on the card, so the card itself only shows up once the zoom is done.
	preview.self_modulate.a = 0.0
	show()
	_refresh_card_states()
	title_label.text = "Level %d" % LevelManager.current_level_number
	score_label.text = "Total score: %.1f" % DamageManager.score
	# Wait for the containers to lay out the cards before reading their positions.
	await get_tree().process_frame

	_zoom_rect = _create_zoom_rect(snapshot, get_level_screen_rect(get_viewport()))
	var target := preview.get_global_rect()

	var tween := _create_zoom_tween()
	tween.tween_property(_zoom_rect, "global_position", target.position, ZOOM_DURATION)
	tween.tween_property(_zoom_rect, "size", target.size, ZOOM_DURATION)
	tween.tween_property(background, "modulate:a", 1.0, ZOOM_DURATION)
	tween.tween_property(outer_margin, "modulate:a", 1.0, ZOOM_DURATION)
	await tween.finished

	preview.self_modulate.a = 1.0
	_free_zoom_rect()


## The player turns into a bat in the middle of the card of the finished level ([param from_index]),
## flies to the card of the level currently selected in [LevelManager] and turns back there.
## [param empty_snapshot] is the finished level without the player, shown once the bat appears. If it
## is null, the card is a live preview and its player is hidden instead.
## Returns once the bat has turned back on the next card, or right away if the player clicks.
func play_bat_transition(from_index: int, empty_snapshot: Texture2D) -> void:
	var to_index := LevelManager.current_level_index
	var finish := func() -> void:
		_empty_card(from_index, empty_snapshot)
		_set_preview_player_visible(to_index, true)
	var step := _begin_step(func() -> void:
		bat.stop()
		finish.call()
	)
	_animate_bat(step, from_index, to_index, empty_snapshot, finish)
	await _step_finished


## Waits [param seconds], not counting the time the game is paused (e.g. in the options menu).
## Returns early if the player clicks, or right away if they already skipped ahead.
func wait(seconds: float) -> void:
	if _skipped:
		return
	var step := _begin_step(Callable())
	get_tree().create_timer(seconds, false).timeout.connect(_end_step.bind(step))
	await _step_finished


## Waits until the transit music is [member zoom_in_music_lead] seconds from its end.
## Returns early if the player clicks, or right away if they already skipped ahead.
func wait_for_transit_music() -> void:
	await wait(maxf(_transit_music_time_left() - zoom_in_music_lead, 0.0))


func _animate_bat(step: int, from_index: int, to_index: int, empty_snapshot: Texture2D, finish: Callable) -> void:
	var from_preview: TextureRect = _cards[from_index]["preview"]
	var to_preview: TextureRect = _cards[to_index]["preview"]
	await bat.appear_at(from_preview.get_global_rect().get_center(), BAT_SMOKE_SCALE)
	if not _is_step_running(step):
		return
	_empty_card(from_index, empty_snapshot)
	await bat.fly_to(to_preview.get_global_rect().get_center(), BAT_FLY_DURATION)
	if not _is_step_running(step):
		return
	await bat.disappear(BAT_SMOKE_SCALE)
	if not _is_step_running(step):
		return
	finish.call()
	_end_step(step)


## Starts a step the player can skip with a click. [param on_skip] runs if they do, before the step ends.
## Returns the step's id, to pass to [method _end_step] and [method _is_step_running].
func _begin_step(on_skip: Callable) -> int:
	_step_id += 1
	var step := _step_id
	_skip_step = func() -> void:
		_skipped = true
		if on_skip.is_valid():
			on_skip.call()
		_end_step(step)
	return step


func _is_step_running(step: int) -> bool:
	return step == _step_id and _skip_step.is_valid()


## Ends [param step] if it is still running, letting whoever waits on it carry on.
func _end_step(step: int) -> void:
	if not _is_step_running(step):
		return
	_skip_step = Callable()
	_step_finished.emit()


func _input(event: InputEvent) -> void:
	if not _skip_step.is_valid() or get_tree().paused:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event != null and mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_skip_step.call()


## Plays the transit music from the start, cross-fading from the level music (which stops once silent).
func _play_transit_music() -> void:
	_transit_play_id += 1
	if LevelMusic.is_active() and not _level_music_out:
		_level_music_out = true
		LevelMusic.fade_out(transit_fade_in_time)
	_set_transit_music_loudness(0.0)
	transit_music.play()
	_fade_transit_music(1.0, transit_fade_in_time)


## Seconds left of the transit music, or 0 if it is not playing.
func _transit_music_time_left() -> float:
	if not transit_music.playing:
		return 0.0
	return transit_music.stream.get_length() - transit_music.get_playback_position()


## Waits until the transit music is [member transit_fade_out_time] seconds from its end, then cross-fades out.
func _fade_out_transit_music_at_end() -> void:
	var play_id := _transit_play_id
	await get_tree().create_timer(maxf(_transit_music_time_left() - transit_fade_out_time, 0.0), false).timeout
	if play_id == _transit_play_id and transit_music.playing:
		_fade_out_transit_music(minf(transit_fade_out_time, _transit_music_time_left()))


## Cross-fades from the transit music into the next level's music over [param duration] seconds,
## then stops the transit music. Runs on its own, so a long fade does not hold up the zoom.
func _fade_out_transit_music(duration: float) -> void:
	_resume_level_music(duration)
	_fade_transit_music(0.0, duration).finished.connect(_stop_transit_music)


## Fades the transit music to [param target_loudness] (1 = normal volume, 0 = silent).
func _fade_transit_music(target_loudness: float, duration: float) -> Tween:
	if _transit_fade != null:
		_transit_fade.kill()
	_transit_fade = _create_fade_tween(target_loudness > _transit_loudness)
	_transit_fade.tween_method(_set_transit_music_loudness, _transit_loudness, target_loudness, maxf(duration, 0.01))
	return _transit_fade


## [param loudness] goes from 1 (normal volume) to 0 (silent). Fading this evenly sounds smooth,
## while fading the decibels evenly makes the music almost silent within the first moments.
func _set_transit_music_loudness(loudness: float) -> void:
	_transit_loudness = loudness
	transit_music.volume_db = _transit_music_db + linear_to_db(maxf(loudness, 0.001))


## Curves that keep the total loudness steady while one music fades in and the other fades out.
func _create_fade_tween(fading_in: bool) -> Tween:
	return create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if fading_in else Tween.EASE_IN)


## Starts the level music again from its beginning (the next level is coming in), fading in over
## [param duration] seconds. Does nothing if it was not turned off for the transit music.
func _resume_level_music(duration: float) -> void:
	if not _level_music_out:
		return
	_level_music_out = false
	LevelMusic.play_level(duration)


## Stops the transit music. If the level music was not brought back yet, it fades back in too,
## unless [param leaving] (this menu is leaving the tree, and LevelMenu brings the menu music back).
func _stop_transit_music(leaving: bool = false) -> void:
	_transit_play_id += 1
	if _transit_fade != null:
		_transit_fade.kill()
	transit_music.stop()
	_set_transit_music_loudness(1.0)
	if leaving:
		_level_music_out = false
	else:
		_resume_level_music(skip_music_fade_time)


func _exit_tree() -> void:
	_stop_transit_music(true)


## Hides the menu completely.
func close() -> void:
	_free_zoom_rect()
	bat.hide()
	hide()
	_reset_visuals()


func _reset_visuals() -> void:
	background.modulate.a = 1.0
	outer_margin.modulate.a = 1.0


func _create_zoom_tween() -> Tween:
	return create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Creates a picture that sits above everything else in the menu and covers [param rect].
func _create_zoom_rect(texture: Texture2D, rect: Rect2) -> TextureRect:
	_free_zoom_rect()
	var zoom_rect := TextureRect.new()
	zoom_rect.top_level = true
	zoom_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zoom_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	zoom_rect.stretch_mode = TextureRect.STRETCH_SCALE
	zoom_rect.texture = texture
	add_child(zoom_rect)
	zoom_rect.global_position = rect.position
	zoom_rect.size = rect.size
	return zoom_rect


func _free_zoom_rect() -> void:
	if is_instance_valid(_zoom_rect):
		_zoom_rect.queue_free()
	_zoom_rect = null


## Replaces the cards with the one of [param level_index] on the left and the next level (if any) on
## the right. [param snapshot], if given, is shown on the left card instead of a fresh preview of the level.
func _build_level_previews(level_index: int, snapshot: Texture2D = null) -> void:
	_cards.clear()
	for child in level_previews.get_children():
		level_previews.remove_child(child)
		child.queue_free()

	# The left card is always the level being played right now. The right one is the level that
	# LevelManager picked to come next (in an endless run, a random level other than this one).
	_first_card_index = level_index
	var level_number := LevelManager.current_level_number
	_add_preview_card(level_index, level_number, snapshot)
	var next_index := LevelManager.next_level_index
	if next_index >= 0 and next_index < LevelManager.LEVEL_SCENES.size() and next_index != level_index:
		_add_preview_card(next_index, level_number + 1)


func _add_preview_card(level_index: int, level_number: int, snapshot: Texture2D = null) -> void:
	var card := _create_preview_card(level_index, level_number, snapshot)
	_cards[level_index] = card
	level_previews.add_child(card["panel"])


## Creates the card of [param level_index], showing [param snapshot] if given or else a preview of the level.
## [param level_number] is how deep in the run the card's level is, shown in its caption.
func _create_preview_card(level_index: int, level_number: int, snapshot: Texture2D = null) -> Dictionary:
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	# The preview viewport keeps its full size and is only scaled down when drawn.
	var preview := TextureRect.new()
	preview.custom_minimum_size = PREVIEW_CARD_SIZE
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_SCALE
	var viewport: SubViewport = null
	var player: Player = null
	if snapshot != null:
		preview.texture = snapshot
	else:
		viewport = _create_preview_viewport(LevelManager.LEVEL_SCENES[level_index])
		# The player only shows up in the current level. The next one gets it when the bat flies in.
		player = _find_player(viewport)
		if player != null:
			player.visible = level_index == LevelManager.current_level_index
		preview.add_child(viewport)
		preview.texture = viewport.get_texture()
	box.add_child(preview)

	var name_label := Label.new()
	name_label.text = "Level %d" % level_number
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 22)
	box.add_child(name_label)

	var state_label := Label.new()
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.add_theme_font_size_override("font_size", 16)
	box.add_child(state_label)

	return {
		"panel": panel,
		"preview": preview,
		"state_label": state_label,
		"viewport": viewport,
		"player": player,
	}


## Removes the player from the card of [param level_index]: shows [param empty_snapshot] if given,
## otherwise hides the player in the card's live preview.
func _empty_card(level_index: int, empty_snapshot: Texture2D) -> void:
	if empty_snapshot != null:
		var preview: TextureRect = _cards[level_index]["preview"]
		preview.texture = empty_snapshot
	else:
		_set_preview_player_visible(level_index, false)


## Shows or hides the player in the preview of [param level_index] and draws the preview again.
func _set_preview_player_visible(level_index: int, shown: bool) -> void:
	var player: Player = _cards[level_index]["player"]
	if player == null:
		return
	player.visible = shown
	var viewport: SubViewport = _cards[level_index]["viewport"]
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _find_player(node: Node) -> Player:
	if node is Player:
		return node
	for child in node.get_children():
		var player := _find_player(child)
		if player != null:
			return player
	return null


## Updates the border, dimming and caption of every card to match the current level.
func _refresh_card_states() -> void:
	for index in _cards:
		var is_current := index == LevelManager.current_level_index
		# Only the left card can be completed: it is the level the bat flies away from.
		var is_completed := index == _first_card_index and not is_current
		var panel: PanelContainer = _cards[index]["panel"]
		var state_label: Label = _cards[index]["state_label"]
		panel.add_theme_stylebox_override("panel", _create_card_style(is_current))
		panel.modulate = Color(1.0, 1.0, 1.0, 0.55) if is_completed else Color.WHITE
		state_label.text = "Completed" if is_completed else ("Current" if is_current else "Upcoming")
		state_label.modulate = CURRENT_COLOR if is_current else Color(0.75, 0.75, 0.75)


func _create_card_style(is_current: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.04, 0.05, 0.9)
	style.border_color = CURRENT_COLOR if is_current else OTHER_COLOR
	style.set_border_width_all(4 if is_current else 2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	return style


## Renders [param level_scene] once into its own isolated 2D world so the preview never touches the real level.
func _create_preview_viewport(level_scene: PackedScene) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(LEVEL_RECT.size)
	viewport.world_2d = World2D.new()
	# Transparent so the preview lines up with the real level, which is drawn over the game background.
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var level := level_scene.instantiate()
	# Previews are static: no scripts running and no props that LevelMenu would try to activate.
	level.process_mode = Node.PROCESS_MODE_DISABLED
	_remove_from_props_group(level)
	viewport.add_child(level)
	return viewport


func _remove_from_props_group(node: Node) -> void:
	if node.is_in_group("props"):
		node.remove_from_group("props")
	for child in node.get_children():
		_remove_from_props_group(child)
