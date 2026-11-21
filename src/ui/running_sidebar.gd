class_name RunningHUD extends MarginContainer

@onready var settings_button: Button = $VBoxContainer/TopBar/SettingsButton
@onready var damage_label: Label = $VBoxContainer/ContentMargin/ContentVBox/ScoreSection/DamageLabel
@onready var damage_progress_bar: ProgressBar = $VBoxContainer/ContentMargin/ContentVBox/ProgressSection/DamageProgressBar
@onready var next_level_button: Button = $VBoxContainer/ActionsRow/NextLevelButton
@onready var restart_button: Button = $VBoxContainer/ActionsRow/RestartButton
@onready var time_label: Label = $MarginContainer/TimeLabel
@onready var full_meter_particles: Node2D = $VBoxContainer/ContentMargin/ContentVBox/ProgressSection/FullMeterParticles

signal opened_options
signal next_level_pressed
signal restart_pressed

func _on_settings_button_pressed() -> void:
	opened_options.emit()

func _on_next_level_button_pressed() -> void:
	next_level_pressed.emit()

func _on_restart_button_pressed() -> void:
	restart_pressed.emit()

func set_damage(damage: float, target: float) -> void:
	damage_label.text = "Rank: %s" % [DamageManager.get_rank(damage, target)]
	damage_progress_bar.max_value = target
	damage_progress_bar.value = clampf(damage, 0.0, target)
	
	if damage >= target:
		full_meter_particles.show()

func set_next_level_disabled(disabled: bool) -> void:
	next_level_button.disabled = disabled

func set_restart_text(text: String) -> void:
	restart_button.text = text

func set_next_level_text(text: String) -> void:
	next_level_button.text = text
