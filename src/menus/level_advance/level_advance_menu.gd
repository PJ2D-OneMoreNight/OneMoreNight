class_name LevelAdvanceMenu
extends Control

## Emitted when the player presses the button to move on to the level being shown.
signal advance_pressed

## Area of the screen (in viewport coordinates) that the playable level occupies.
## Previews are rendered at this size, so zooming a preview to this rect matches the real level.
const LEVEL_RECT: Rect2 = Rect2(0.0, 0.0, 1000.0, 720.0)
const PREVIEW_CARD_SIZE: Vector2 = Vector2(250, 180)
const ZOOM_DURATION: float = 0.7
const CURRENT_COLOR: Color = Color(1.0, 0.8, 0.45)
const OTHER_COLOR: Color = Color(0.35, 0.3, 0.3)
const BAT_FLY_DURATION: float = 1.0
## The bat is tiny on the cards, so its smoke is made bigger than usual to read well.
const BAT_SMOKE_SCALE: float = Bat.SMOKE_SCALE * 2.0

## One entry per level:
## { "panel": PanelContainer, "preview": TextureRect, "state_label": Label,
##   "viewport": SubViewport, "player": Player (null if the level has none) }
var _cards: Array[Dictionary] = []
var _zoom_rect: TextureRect

@onready var background: ColorRect = $Background
@onready var center_container: CenterContainer = $CenterContainer
@onready var title_label: Label = $CenterContainer/Panel/Margin/VBox/Title
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel
@onready var level_previews: HBoxContainer = $CenterContainer/Panel/Margin/VBox/LevelPreviews
@onready var advance_button: Button = $CenterContainer/Panel/Margin/VBox/AdvanceButton
@onready var bat: Bat = $Bat

## Builds the level cards and shows the menu on the level currently selected in [LevelManager].
func open() -> void:
	_build_level_previews()
	_reset_visuals()
	show()
	show_current_level()


## Highlights the level currently selected in [LevelManager] and enables the advance button.
func show_current_level() -> void:
	var level_number := LevelManager.current_level_number
	var is_first_level := level_number == 1
	title_label.text = "Level %d" % level_number
	score_label.text = "Total score: %.1f" % DamageManager.score
	advance_button.text = "Start" if is_first_level else "Next level"
	advance_button.disabled = false
	_refresh_card_states()
	advance_button.grab_focus()


## Zooms the current level's preview up to the size of the real level. The zoomed preview stays on
## screen afterwards so the caller can load the real level underneath it. Call [method close] after.
func zoom_in() -> void:
	advance_button.disabled = true
	var preview: TextureRect = _cards[LevelManager.current_level_index]["preview"]
	_zoom_rect = _create_zoom_rect(preview.texture, preview.get_global_rect())

	var tween := _create_zoom_tween()
	tween.tween_property(_zoom_rect, "global_position", LEVEL_RECT.position, ZOOM_DURATION)
	tween.tween_property(_zoom_rect, "size", LEVEL_RECT.size, ZOOM_DURATION)
	tween.tween_property(background, "modulate:a", 0.0, ZOOM_DURATION)
	tween.tween_property(center_container, "modulate:a", 0.0, ZOOM_DURATION)
	await tween.finished


## Shows the menu and shrinks [param snapshot] (a picture of the finished level, player included) into
## the card of the level currently selected in [LevelManager].
func zoom_out(snapshot: Texture2D) -> void:
	advance_button.disabled = true
	background.modulate.a = 0.0
	center_container.modulate.a = 0.0
	show()
	_refresh_card_states()
	title_label.text = "Level %d" % LevelManager.current_level_number
	score_label.text = "Total score: %.1f" % DamageManager.score
	# Wait for the containers to lay out the cards before reading their positions.
	await get_tree().process_frame

	var preview: TextureRect = _cards[LevelManager.current_level_index]["preview"]
	_zoom_rect = _create_zoom_rect(snapshot, LEVEL_RECT)
	var target := preview.get_global_rect()

	var tween := _create_zoom_tween()
	tween.tween_property(_zoom_rect, "global_position", target.position, ZOOM_DURATION)
	tween.tween_property(_zoom_rect, "size", target.size, ZOOM_DURATION)
	tween.tween_property(background, "modulate:a", 1.0, ZOOM_DURATION)
	tween.tween_property(center_container, "modulate:a", 1.0, ZOOM_DURATION)
	await tween.finished

	# The card keeps showing the finished level (with its placed items) from now on.
	preview.texture = snapshot
	_free_zoom_rect()


## The player turns into a bat in the middle of the card of the finished level ([param from_index]),
## flies to the card of the level currently selected in [LevelManager] and turns back there.
## [param empty_snapshot] is the finished level without the player, shown once the bat appears.
## The advance button stays disabled until the bat has arrived.
func play_bat_transition(from_index: int, empty_snapshot: Texture2D) -> void:
	advance_button.disabled = true
	var to_index := LevelManager.current_level_index
	var from_preview: TextureRect = _cards[from_index]["preview"]
	var to_preview: TextureRect = _cards[to_index]["preview"]

	await bat.appear_at(from_preview.get_global_rect().get_center(), BAT_SMOKE_SCALE)
	from_preview.texture = empty_snapshot
	await bat.fly_to(to_preview.get_global_rect().get_center(), BAT_FLY_DURATION)
	await bat.disappear(BAT_SMOKE_SCALE)
	_set_preview_player_visible(to_index, true)


## Hides the menu completely.
func close() -> void:
	_free_zoom_rect()
	bat.hide()
	hide()
	_reset_visuals()


func _reset_visuals() -> void:
	background.modulate.a = 1.0
	center_container.modulate.a = 1.0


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


## Creates one preview card per level, in the order defined by [LevelManager].
func _build_level_previews() -> void:
	_cards.clear()
	for child in level_previews.get_children():
		level_previews.remove_child(child)
		child.queue_free()

	for index in LevelManager.LEVEL_SCENES.size():
		var card := _create_preview_card(index)
		_cards.append(card)
		level_previews.add_child(card["panel"])


func _create_preview_card(level_index: int) -> Dictionary:
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	# The preview viewport keeps its full size and is only scaled down when drawn.
	var preview := TextureRect.new()
	preview.custom_minimum_size = PREVIEW_CARD_SIZE
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_SCALE
	var viewport := _create_preview_viewport(LevelManager.LEVEL_SCENES[level_index])
	# The player only shows up in the current level. The others get it when the bat flies in.
	var player := _find_player(viewport)
	if player != null:
		player.visible = level_index == LevelManager.current_level_index
	preview.add_child(viewport)
	preview.texture = viewport.get_texture()
	box.add_child(preview)

	var name_label := Label.new()
	name_label.text = "Level %d" % (level_index + 1)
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
	for index in _cards.size():
		var is_current := index == LevelManager.current_level_index
		var is_completed := index < LevelManager.current_level_index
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


func _on_advance_button_pressed() -> void:
	advance_pressed.emit()
