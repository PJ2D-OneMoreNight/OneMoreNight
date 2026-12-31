class_name DebugOverlay extends CanvasLayer
## Encapsulates all debug logic: physics simulation controls (pause/speed),
## FPS metrics, player body part telemetry, and debug hotkeys.

@onready var fps_counter: Label = $MarginContainer/VBoxContainer/Fps_counter
@onready var physics_pause_button: Button = $MarginContainer/VBoxContainer/PhysicsPauseButton
@onready var physics_speed_label: Label = $MarginContainer/VBoxContainer/PhysicsSpeedLabel
@onready var physics_speed_slider: HSlider = $MarginContainer/VBoxContainer/PhysicsSpeedSlider
@onready var swap_items_button: Button = $MarginContainer/VBoxContainer/SwapItemsButton
@onready var free_bloodied_button: Button = $MarginContainer/VBoxContainer/FreeBloodiedButton
@onready var infinite_restarts_button: Button = $MarginContainer/VBoxContainer/InfiniteRestartsButton
@onready var player_body_info_label: Label = $MarginContainer/VBoxContainer/PlayerBodyInfoLabel
@onready var blood_label: Label = $MarginContainer/VBoxContainer/BloodLabel

var level_menu: LevelMenu = null
var is_physics_paused: bool = false
var physics_speed: float = 1.0
## Fractional accumulator used to step physics at sub-1x speeds.
var _physics_step_accumulator: float = 0.0


## Initialize references and signals. Only call once from LevelMenu._ready().
func setup(p_level_menu: LevelMenu) -> void:
	level_menu = p_level_menu
	physics_pause_button.pressed.connect(_on_physics_pause_button_pressed)
	physics_speed_slider.value_changed.connect(_on_physics_speed_slider_value_changed)
	swap_items_button.pressed.connect(_on_swap_items_button_pressed)
	free_bloodied_button.toggled.connect(_on_free_bloodied_button_toggled)
	free_bloodied_button.set_pressed_no_signal(DebugManager.free_bloodied)
	infinite_restarts_button.toggled.connect(_on_infinite_restarts_button_toggled)
	infinite_restarts_button.set_pressed_no_signal(DebugManager.infinite_restarts)
	_update_pause_button_label()
	DebugManager.debug_mode_toggled.connect(_on_debug_mode_toggled)
	_on_debug_mode_toggled(DebugManager.debug_mode)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("DEBUG_TOGGLE_PHYSICS") and DebugManager.debug_mode:
		toggle_physics_pause()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if DebugManager.debug_mode:
		update_fps_display()
		blood_label.text = "Blood: %d" % DamageManager.get_blood()
		update_player_info(_get_player())
		_update_swap_items_button()

func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		PhysicsServer2D.set_active(false)
		return

	# When debug mode is inactive and speed is default, run physics normally
	if not DebugManager.debug_mode and not is_physics_paused and physics_speed >= 1.0:
		PhysicsServer2D.set_active(true)
		return

	# Control physics stepping according to pause / time-scale settings
	PhysicsServer2D.set_active(should_step_physics())

func _exit_tree() -> void:
	# Ensure physics is never left disabled when changing or reloading scenes
	PhysicsServer2D.set_active(true)


## Updates FPS & physics tick timing displays.
func update_fps_display() -> void:
	fps_counter.text = "FPS: %f\nPhysics Process: %f ms (%.2f %%)" % [
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000,
		(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) / (1.0 / Engine.physics_ticks_per_second)) * 100
	]

## Displays position, velocity and speed of each player body part.
func update_player_info(player: Player) -> void:
	if not is_instance_valid(player):
		player_body_info_label.text = "Player: Not in level"
		return

	var lines: PackedStringArray = ["--- Body Parts ---"]
	for part in player.get_body_parts():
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

## Locates the player instance across dragging, selection, and map children.
func _get_player() -> Player:
	if level_menu == null:
		return null
	if is_instance_valid(level_menu.dragging_item) and level_menu.dragging_item is Player:
		return level_menu.dragging_item as Player
	if is_instance_valid(level_menu.selected_item) and level_menu.selected_item is Player:
		return level_menu.selected_item as Player
	if level_menu.map != null:
		for item in level_menu.map.placed_items:
			if is_instance_valid(item) and item is Player:
				return item as Player
		for child in level_menu.map.get_children():
			if is_instance_valid(child) and child is Player:
				return child as Player
	return null

## Determines whether physics server should tick during this frame.
func should_step_physics() -> bool:
	if is_physics_paused or physics_speed <= 0.0:
		return false
	if physics_speed >= 1.0:
		_physics_step_accumulator = 0.0
		return true
	# Fractional stepping for slow motion
	_physics_step_accumulator += physics_speed
	if _physics_step_accumulator >= 1.0:
		_physics_step_accumulator -= 1.0
		return true
	return false

## Toggles pause state on/off.
func toggle_physics_pause() -> void:
	_on_physics_pause_button_pressed()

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

func _on_debug_mode_toggled(enabled: bool) -> void:
	visible = enabled
	if not enabled:
		PhysicsServer2D.set_active(true)

func _update_swap_items_button() -> void:
	var can_swap := (
		level_menu != null
		and not level_menu.has_started
		and not level_menu.is_transitioning
		and not level_menu.level_advance_menu.visible
		and not level_menu.item_change_layer.visible
	)
	swap_items_button.disabled = not can_swap

func _on_swap_items_button_pressed() -> void:
	if level_menu != null:
		level_menu.open_debug_item_swap()

func _on_free_bloodied_button_toggled(toggled_on: bool) -> void:
	DebugManager.set_free_bloodied(toggled_on)

func _on_infinite_restarts_button_toggled(toggled_on: bool) -> void:
	DebugManager.infinite_restarts = toggled_on
