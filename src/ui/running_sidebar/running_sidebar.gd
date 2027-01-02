class_name RunningHUD extends MarginContainer

const RANK_A_INDEX: int = 4

## Border pixels of the bar texture that never change between empty and full.
## The bar fills bottom to top, so only pixels between these margins count as fill.
const BAR_FILL_TOP_PX: float = 48.0
const BAR_FILL_BOTTOM_PX: float = 50.0
## Size of the `sections` array in progress_sections.gdshader
const MAX_SECTIONS: int = 16

@onready var settings_button: Button = $VBoxContainer/TopBar/SettingsButton
@onready var score_section: Control = $VBoxContainer/TopBar/ScoreSection
@onready var damage_label: Label = $VBoxContainer/TopBar/ScoreSection/HBoxContainer/DamageLabel
@onready var damage_progress_bar: TextureProgressBar = $VBoxContainer/ContentMargin/ContentVBox/ProgressSection/DamageProgressBar
@onready var next_level_button: Button = $VBoxContainer/ActionsRow/NextLevelButton
@onready var restart_button: Button = $VBoxContainer/ActionsRow/RestartButton
@onready var time_label: Label = $MarginContainer/TimeLabel
@onready var full_meter_particles_a: Node2D = $VBoxContainer/ContentMargin/ContentVBox/ProgressSection/FullMeterParticlesA
@onready var full_meter_particles_s: Node2D = $VBoxContainer/ContentMargin/ContentVBox/ProgressSection/FullMeterParticlesS

signal opened_options
signal next_level_pressed
signal restart_pressed

func _ready() -> void:
	var bar_material := damage_progress_bar.material as ShaderMaterial
	bar_material.set_shader_parameter("fill_bottom_px", BAR_FILL_BOTTOM_PX)
	bar_material.set_shader_parameter("fill_top_px", BAR_FILL_TOP_PX)

func _on_settings_button_pressed() -> void:
	opened_options.emit()

func _on_next_level_button_pressed() -> void:
	next_level_pressed.emit()

func _on_restart_button_pressed() -> void:
	restart_pressed.emit()

func on_threshold_passed() -> void:
	var scale_tween: Tween = create_tween()
	scale_tween.tween_property(damage_label, "offset_transform_scale", Vector2(2.5, 2.5), 0.1)
	scale_tween.tween_property(damage_label, "offset_transform_scale", Vector2.ONE, 0.2)
	
	var rotation_tween: Tween = create_tween()
	rotation_tween.tween_property(damage_label, "offset_transform_rotation", deg_to_rad([-20, -15, 15, 20].pick_random()), 0.1).set_trans(Tween.TRANS_EXPO)
	rotation_tween.tween_property(damage_label, "offset_transform_rotation", 0, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_IN_OUT)
	
	
	var tween: Tween = create_tween()
	tween.tween_subtween(scale_tween)
	tween.set_parallel()
	tween.tween_subtween(rotation_tween)

func _get_color_for_rank(rank: String) -> Color:
	match rank:
		"S":
			return Color.RED
		"A":
			return Color.ORANGE_RED
		"B":
			return Color.DARK_ORANGE
		"C":
			return Color.ORANGE
		"D":
			return Color.YELLOW
		_:
			return Color.WHITE

func set_damage(damage: float, target: float) -> void:
	var rank := DamageManager.get_rank(damage, target)
	var rank_index := DamageManager.RANKS.find(rank)
	var thresholds := DamageManager.get_rank_thresholds_for_target(target)
	var last_index := DamageManager.RANKS.size() - 1
	damage_label.text = "%s" % [rank]
	damage_label.add_theme_color_override("font_color", _get_color_for_rank(rank))

	# Work in texture pixels so the borders do not count as fill.
	var s_threshold := thresholds[last_index]
	var texture_height := float(damage_progress_bar.texture_progress.get_height())
	var fill_height := texture_height - BAR_FILL_TOP_PX - BAR_FILL_BOTTOM_PX
	var fill_ratio := clampf(damage / s_threshold, 0.0, 1.0)
	damage_progress_bar.max_value = texture_height
	damage_progress_bar.value = BAR_FILL_BOTTOM_PX + fill_ratio * fill_height

	# Section lines for D..A (F and D share a threshold; S is the top of the bar)
	var section_ratios := PackedFloat32Array()
	for i in range(1, last_index):
		section_ratios.append(thresholds[i] / s_threshold)
	var section_count := section_ratios.size()
	section_ratios.resize(MAX_SECTIONS) # array uniform needs its full length
	var bar_material := damage_progress_bar.material as ShaderMaterial
	bar_material.set_shader_parameter("sections", section_ratios)
	bar_material.set_shader_parameter("section_count", section_count)

	# Particles
	full_meter_particles_a.visible = rank_index >= RANK_A_INDEX
	full_meter_particles_s.visible = rank_index == last_index

## Where the rank and its progress bar are on screen, in viewport coordinates.
func get_rank_rects() -> Array[Rect2]:
	# The bar draws its texture at its own size, which is not the size of the control.
	var cross_rect := Rect2(Vector2.ZERO, damage_progress_bar.texture_under.get_size())
	return [
		TutorialCoach.get_control_rect(score_section),
		damage_progress_bar.get_global_transform_with_canvas() * cross_rect,
	]

func set_next_level_disabled(disabled: bool) -> void:
	next_level_button.disabled = disabled

func set_restarts_remaining(remaining: int) -> void:
	restart_button.text = "Restart\n(%d)" % remaining if remaining > 0 else "Give up"

func set_next_level_text(text: String) -> void:
	next_level_button.text = text
