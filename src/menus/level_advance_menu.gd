class_name LevelAdvanceMenu
extends Control

## Emitted when the player presses the button to move on to the level being shown.
signal advance_pressed

const PREVIEW_VIEWPORT_SIZE: Vector2i = Vector2i(1000, 720)
const PREVIEW_CARD_SIZE: Vector2 = Vector2(250, 180)
const CURRENT_COLOR: Color = Color(1.0, 0.8, 0.45)
const OTHER_COLOR: Color = Color(0.35, 0.3, 0.3)

@onready var title_label: Label = $CenterContainer/Panel/Margin/VBox/Title
@onready var score_label: Label = $CenterContainer/Panel/Margin/VBox/ScoreLabel
@onready var level_previews: HBoxContainer = $CenterContainer/Panel/Margin/VBox/LevelPreviews
@onready var advance_button: Button = $CenterContainer/Panel/Margin/VBox/AdvanceButton


func _ready() -> void:
	advance_button.pressed.connect(_on_advance_button_pressed)


## Shows the menu for the level currently selected in [LevelManager].
func open() -> void:
	var level_number := LevelManager.current_level_number
	var is_first_level := level_number == 1
	title_label.text = "Level %d" % level_number
	score_label.text = "Total score: %.1f" % DamageManager.score
	score_label.visible = not is_first_level
	advance_button.text = "Start" if is_first_level else "Next level"
	_build_level_previews()
	show()
	advance_button.grab_focus()


## Creates one preview card per level, in the order defined by [LevelManager].
func _build_level_previews() -> void:
	for child in level_previews.get_children():
		level_previews.remove_child(child)
		child.queue_free()

	for index in LevelManager.LEVEL_SCENES.size():
		level_previews.add_child(_create_preview_card(index))


func _create_preview_card(level_index: int) -> Control:
	var is_current := level_index == LevelManager.current_level_index
	var is_completed := level_index < LevelManager.current_level_index

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _create_card_style(is_current))
	if is_completed:
		card.modulate = Color(1.0, 1.0, 1.0, 0.55)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	# The preview viewport keeps its full size and is only scaled down when drawn.
	var preview := TextureRect.new()
	preview.custom_minimum_size = PREVIEW_CARD_SIZE
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var viewport := _create_preview_viewport(LevelManager.LEVEL_SCENES[level_index])
	preview.add_child(viewport)
	preview.texture = viewport.get_texture()
	box.add_child(preview)

	var name_label := Label.new()
	name_label.text = "Level %d" % (level_index + 1)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 22)
	box.add_child(name_label)

	var state_label := Label.new()
	state_label.text = "Completed" if is_completed else ("Current" if is_current else "Upcoming")
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.add_theme_font_size_override("font_size", 16)
	state_label.modulate = CURRENT_COLOR if is_current else Color(0.75, 0.75, 0.75)
	box.add_child(state_label)
	return card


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
	viewport.size = PREVIEW_VIEWPORT_SIZE
	viewport.world_2d = World2D.new()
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
	hide()
	advance_pressed.emit()
