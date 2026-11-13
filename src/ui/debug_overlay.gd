class_name DebugOverlay extends CanvasLayer
## Debug overlay attached to the DEBUG_UI node inside LevelMenu.
## Manages physics pause/speed controls, FPS display, and player body-part info.

# ── Node references ──────────────────────────────────────────────────────────

@onready var fps_counter: Label = $MarginContainer/VBoxContainer/Fps_counter
@onready var physics_pause_button: Button = $MarginContainer/VBoxContainer/PhysicsPauseButton
@onready var physics_speed_label: Label = $MarginContainer/VBoxContainer/PhysicsSpeedLabel
@onready var physics_speed_slider: HSlider = $MarginContainer/VBoxContainer/PhysicsSpeedSlider
@onready var player_body_info_label: Label = $MarginContainer/VBoxContainer/PlayerBodyInfoLabel

# ── Debug physics state ──────────────────────────────────────────────────────

var is_physics_paused: bool = false
var physics_speed: float = 1.0
## Fractional accumulator used to step physics at sub-1x speeds.
var _physics_step_accumulator: float = 0.0

# ── Public helpers ───────────────────────────────────────────────────────────

## Call from LevelMenu._ready() after the overlay node is available.
func setup() -> void:
	physics_pause_button.pressed.connect(_on_physics_pause_button_pressed)
	physics_speed_slider.value_changed.connect(_on_physics_speed_slider_value_changed)
	_update_pause_button_label()
	DebugManager.debug_mode_toggled.connect(_on_debug_mode_toggled)
	_on_debug_mode_toggled(DebugManager.debug_mode)

## Update FPS & physics-process stats. Call every frame from _process.
func update_fps_display() -> void:
	fps_counter.text = "FPS: %f\nPhysics Process: %f ms (%.2f %%)" % [
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000,
		(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) / (1.0 / Engine.physics_ticks_per_second)) * 100
	]

## Display velocity/position for every PlayerPart on the given player.
func update_player_info(player: Player) -> void:
	if not is_instance_valid(player):
		player_body_info_label.text = "Player: Not in level"
		return

	var lines: PackedStringArray = ["--- Body Parts ---"]
	for child in player.get_children():
		if is_instance_valid(child) and child is PlayerPart:
			var part := child as PlayerPart
			var vel: Vector2 = part.linear_velocity
			var pos: Vector2 = part.global_position
			lines.append("%s: pos(%.0f, %.0f) vel(%.1f, %.1f) spd: %.1f" % [
				part.name,
				pos.x,
				pos.y,
				vel.x,
				vel.y,
				vel.length()
			])
	player_body_info_label.text = "\n".join(lines)

## Decide whether the physics server should step this tick.
## Returns true when the step should run, false to skip it.
func should_step_physics() -> bool:
	if is_physics_paused or physics_speed <= 0.0:
		return false
	if physics_speed >= 1.0:
		_physics_step_accumulator = 0.0
		return true
	# Sub-1x speed: accumulate fractional ticks
	_physics_step_accumulator += physics_speed
	if _physics_step_accumulator >= 1.0:
		_physics_step_accumulator -= 1.0
		return true
	return false

## Toggle physics pause via hotkey (called from LevelMenu._input).
func toggle_physics_pause() -> void:
	_on_physics_pause_button_pressed()

# ── Internal callbacks ───────────────────────────────────────────────────────

func _on_debug_mode_toggled(enabled: bool) -> void:
	visible = enabled
	if not enabled:
		# Ensure physics isn't left frozen when debug mode is turned off
		PhysicsServer2D.set_active(true)

func _on_physics_pause_button_pressed() -> void:
	if is_physics_paused or physics_speed == 0.0:
		is_physics_paused = false
		if physics_speed == 0.0:
			physics_speed = 1.0
			physics_speed_slider.value = 1.0
	else:
		is_physics_paused = true
	_update_pause_button_label()

func _on_physics_speed_slider_value_changed(val: float) -> void:
	physics_speed = val
	physics_speed_label.text = "Physics Speed: %.2f" % val
	if val > 0.0 and is_physics_paused:
		is_physics_paused = false
	_update_pause_button_label()

func _update_pause_button_label() -> void:
	if is_physics_paused or physics_speed == 0.0:
		physics_pause_button.text = "Resume Physics"
	else:
		physics_pause_button.text = "Pause Physics"
