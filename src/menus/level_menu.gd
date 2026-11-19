class_name LevelMenu extends Node2D

## Threshold (in pixels) of the movement needed to trigger a drag for an existing item.
const DRAG_THRESHOLD: float = 8.0
const ITEM_CHANGE_SCENE_PATH: String = "res://src/menus/item_change_menu.tscn"
const WIN_SCENE_PATH: String = "res://src/menus/win_menu.tscn"
const LOSE_SCENE_PATH: String = "res://src/menus/lose_menu.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://src/menus/main_menu.tscn"
const PLAYER_IDLE_TIMEOUT: float = 5.0
const PLAYER_IDLE_LINEAR_SPEED: float = 20.0
const SFX_PITCH: Script = preload("res://src/audio/sfx_pitch.gd")

@export var sandbox_mode: bool = false
@export var base_multipliers: Array[float] = [4.0, 3.0, 2.0, 1.0]

var item_multipliers: Array[float]:
	get:
		return base_multipliers
	set(value):
		base_multipliers = value

var map: Map
var damage_target: float
var pre_run_item_placements: Array[Dictionary] = []

var inventory: Inventory

@onready var options_menu: OptionsMenu = $OptionsLayer/OptionsMenu
@onready var placement_hud: PlacementHUD = $PlacementHUD
@onready var running_hud: RunningHUD = $RunningHUD
@onready var score_label: Label = $HUD/ScoreLabel
@onready var rank_label: Label = $HUD/RankLabel
@onready var item_multiplier_label: Label = $HUD/ItemMultiplierLabel

@onready var debug_ui: CanvasLayer = $DEBUG_UI
@onready var debug_fps_counter: Label = $DEBUG_UI/MarginContainer/VBoxContainer/Fps_counter
@onready var debug_physics_pause_button: Button = $DEBUG_UI/MarginContainer/VBoxContainer/PhysicsPauseButton
@onready var debug_physics_speed_label: Label = $DEBUG_UI/MarginContainer/VBoxContainer/PhysicsSpeedLabel
@onready var debug_physics_speed_slider: HSlider = $DEBUG_UI/MarginContainer/VBoxContainer/PhysicsSpeedSlider
@onready var debug_player_body_info_label: Label = $DEBUG_UI/MarginContainer/VBoxContainer/PlayerBodyInfoLabel
@onready var level_container: Node2D = $Level
@onready var item_audio_panner: ItemAudioPanner = $ItemAudioPanner
@onready var threshold_scream_audio: AudioStreamPlayer = $ThresholdScreamAudio

var debug_is_physics_paused: bool = false
var debug_physics_speed: float = 1.0
var debug_physics_step_accumulator: float = 0.0

var dragging_item: Item = null
var selected_item: Item = null
var equipped_scene: PackedScene = null
var equipped_spawner: ItemSpawner = null
var has_started := false
var level_completed := false
var current_rank: String = "-"
var rank_initialized := false
var item_base_multipliers: Dictionary = {}
var player_idle_time: float = 0.0
var idle_timeout_in_progress: bool = false

var is_pointer_down := false
var drag_gesture_started := false
var pointer_press_position := Vector2.ZERO
var drag_preview_mouse_position := Vector2.ZERO

var is_dragging_placed_item := false
var drag_original_cell := Vector2i.ZERO
var drag_original_rotation := 0

func _ready() -> void:
	if not _load_level_instance():
		return
	item_audio_panner.map = map

	inventory = placement_hud.inventory

	damage_target = DamageManager.get_threshold_for_level(LevelManager.current_level_number)
	running_hud.damage_progress_bar.max_value = damage_target
	if LevelManager.is_last_level():
		running_hud.set_next_level_text("Terminar")
	if not sandbox_mode and LevelManager.restarts_used_this_level >= LevelManager.MAX_RESTARTS_PER_LEVEL:
		running_hud.set_restart_text("Desistir")
	DamageManager.start_level()
	_connect_player_damage_signals()
	_on_player_took_damage(0.0)
	running_hud.hide()
	placement_hud.show()
	_update_score_label()
	_update_rank_label(0.0)
	_on_debug_mode_toggled(DebugManager.debug_mode)
	
	options_menu.resumed.connect(close_options)
	options_menu.gave_up.connect(back_to_main_menu)
	
	placement_hud.cleared_grid.connect(_clear_placed_items)
	placement_hud.started.connect(_on_start)
	placement_hud.opened_options.connect(open_options)
	
	running_hud.next_level_pressed.connect(_on_next_level_button_pressed)
	running_hud.restart_pressed.connect(_on_restart_button_pressed)
	running_hud.opened_options.connect(open_options)
	running_hud.set_next_level_disabled(true)
	if sandbox_mode:
		running_hud.next_level_button.hide()
	inventory.map = map
	inventory.populate(ItemsManager.item_scenes)
	_connect_item_spawners()
	_initialize_item_base_multipliers()
	_update_item_multipliers()
	_update_action_buttons()
	
	debug_physics_pause_button.pressed.connect(_on_physics_pause_button_pressed)
	debug_physics_speed_slider.value_changed.connect(_on_physics_speed_slider_value_changed)
	_update_physics_pause_ui()
	
	DebugManager.debug_mode_toggled.connect(_on_debug_mode_toggled)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if get_tree().paused:
			close_options()
		else:
			open_options()

func _load_level_instance() -> bool:
	var level_scene := LevelManager.get_current_scene()
	if level_scene == null:
		return false
	var instance := level_scene.instantiate() as Node2D
	if instance == null:
		push_error("LevelMenu: current level scene root is not a Node2D.")
		return false
	level_container.add_child(instance)
	map = instance.get_node_or_null("Map") as Map
	if map == null:
		push_error("LevelMenu: current level scene does not contain a Map.")
		instance.queue_free()
		return false
	return true

func _connect_player_damage_signals() -> void:
	for item in map.placed_items:
		if item is Player:
			var callback := Callable(self, "_on_player_took_damage")
			if not item.took_damage.is_connected(callback):
				item.took_damage.connect(callback)

func _connect_item_spawners() -> void:
	for spawner in inventory.get_item_spawners():
		spawner.map = map
		var callback := Callable(self, "_on_item_spawner_spawned")
		if not spawner.item_spawned.is_connected(callback):
			spawner.item_spawned.connect(callback)

func _on_item_spawner_spawned(item: Item, scene: PackedScene, spawner: ItemSpawner) -> void:
	if has_started:
		item.queue_free()
		return
	if item is Player:
		if _has_player():
			push_warning("LevelMenu: a player is already present on the map.")
			item.queue_free()
			return
		item.took_damage.connect(_on_player_took_damage)
	if equipped_spawner == spawner and dragging_item != null and not is_dragging_placed_item:
		item.queue_free()
		_cancel_equipped_item()
		return
	if dragging_item != null and is_instance_valid(dragging_item):
		_cancel_equipped_item()
	equipped_scene = scene if spawner.can_place_multiple else null
	_set_equipped_spawner(spawner)
	if item_base_multipliers.has(scene.resource_path):
		item.base_multiplier = item_base_multipliers[scene.resource_path]
	start_dragging(item)
	_update_item_multipliers()
	# A spawner click selects an item. It does not start a map drag gesture.
	is_pointer_down = false

func start_dragging(item: Item) -> void:
	if has_started:
		return
	if dragging_item != null and is_instance_valid(dragging_item):
		if is_dragging_placed_item:
			map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
		else:
			dragging_item.queue_free()

	_deselect_item()
	dragging_item = item

	is_dragging_placed_item = map.placed_items.has(item)
	if is_dragging_placed_item:
		drag_original_cell = item.grid_position
		drag_original_rotation = item.rotated
		map.release_item(item)

	dragging_item.z_index = 10
	dragging_item.set_placement_state(Item.PlacementState.PLACEABLE)
	is_pointer_down = true
	drag_gesture_started = false
	pointer_press_position = get_viewport().get_mouse_position()
	_update_action_buttons()
	_update_drag_preview(get_global_mouse_position())

func start() -> void:
	if has_started or not _has_player():
		return
	if not _capture_pre_run_item_placements():
		return
	_update_item_multipliers()
	has_started = true
	player_idle_time = 0.0
	idle_timeout_in_progress = false
	_deselect_item()
	placement_hud.hide()
	running_hud.show()
	_on_player_took_damage(0.0)
	
	if map.hide_on_start:
		map.hide_outline()
	
	# Activate all items
	for item in map.placed_items:
		if is_instance_valid(item):
			item.activate()
	
	# Activate all props
	for prop in get_tree().get_nodes_in_group("props"):
		prop.activate()
	
	equipped_scene = null
	_set_equipped_spawner(null)
	if dragging_item != null and is_instance_valid(dragging_item):
		if is_dragging_placed_item:
			map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
		else:
			dragging_item.queue_free()
		dragging_item = null
		is_dragging_placed_item = false

func _on_start() -> void:
	start()

func _has_player() -> bool:
	for item in map.placed_items:
		if is_instance_valid(item) and item is Player:
			return true
	return false

func _initialize_item_base_multipliers() -> void:
	item_base_multipliers.clear()
	if inventory != null:
		var shuffled_multipliers := base_multipliers.duplicate()
		shuffled_multipliers.shuffle()
		var spawners := inventory.get_item_spawners()
		for i in range(spawners.size()):
			var spawner := spawners[i]
			if spawner.item_scene == null:
				continue
			var template := spawner.item_scene.instantiate() as Item
			if template == null:
				continue
			var base_mult: float = shuffled_multipliers[i] if i < shuffled_multipliers.size() else template.base_multiplier
			item_base_multipliers[spawner.item_scene.resource_path] = base_mult
			item_base_multipliers[template.get_script()] = base_mult
			template.queue_free()

	if map != null:
		for item in map.placed_items:
			if not is_instance_valid(item) or item is Player:
				continue
			var script_key: Script = item.get_script()
			var base_mult: float
			if item_base_multipliers.has(script_key):
				base_mult = item_base_multipliers[script_key]
			elif item_base_multipliers.has(item.scene_file_path):
				base_mult = item_base_multipliers[item.scene_file_path]
			else:
				base_mult = item.base_multiplier
			item.base_multiplier = base_mult

func _update_item_multipliers() -> void:
	if inventory == null or map == null:
		return

	var lines: PackedStringArray = ["Item multipliers:"]

	for spawner in inventory.get_item_spawners():
		if spawner.item_scene == null:
			continue
		var template := spawner.item_scene.instantiate() as Item
		if template == null:
			continue

		var scene_key := spawner.item_scene.resource_path
		var base_mult: float = item_base_multipliers.get(scene_key, template.base_multiplier)

		var items: Array[Item] = []
		for item in map.placed_items:
			if is_instance_valid(item) and not (item is Player):
				if item.scene_file_path == scene_key or item.get_script() == template.get_script():
					item.base_multiplier = base_mult
					items.append(item)

		var current_multiplier := maxf(
			0.5,
			base_mult - template.multiplier_reduction * maxi(0, items.size() - 1)
		)
		for placed_item in items:
			placed_item.multiplier = current_multiplier

		lines.append("%s: x%s" % [template.name, current_multiplier])
		template.queue_free()

	if lines.size() == 1:
		lines.append("None")
	item_multiplier_label.text = "\n".join(lines)

func _capture_pre_run_item_placements() -> bool:
	var placements: Array[Dictionary] = []
	for item in map.placed_items:
		if not is_instance_valid(item):
			continue
		if item.scene_file_path.is_empty():
			push_error("LevelMenu: item '%s' has no source scene to restore." % item.name)
			return false
		var item_scene := ResourceLoader.load(item.scene_file_path) as PackedScene
		if item_scene == null:
			push_error("LevelMenu: could not find the scene for item '%s'." % item.name)
			return false
		placements.append({
			"scene": item_scene,
			"cell": item.grid_position,
			"rotation": item.rotated,
		})
	pre_run_item_placements = placements
	return true

func _on_player_took_damage(damage: float) -> void:
	if has_started:
		player_idle_time = 0.0
	running_hud.set_damage(damage, damage_target)
	_update_score_label()
	_update_rank_label(damage)
	var reached_threshold := damage >= damage_target
	level_completed = reached_threshold
	running_hud.set_next_level_disabled(not level_completed)

func _update_score_label() -> void:
	score_label.text = "Score: %.1f" % DamageManager.score

func _update_rank_label(score: float) -> void:
	var new_rank := DamageManager.get_rank_for_score(score, damage_target)
	if rank_initialized and new_rank != current_rank:
		SFX_PITCH.play_sfx(threshold_scream_audio)
	if new_rank != current_rank:
		current_rank = new_rank
	rank_initialized = true
	rank_label.text = "Rank: %s" % current_rank

func _on_next_level_button_pressed() -> void:
	if not level_completed or sandbox_mode:
		return
	if LevelManager.is_last_level():
		var win_error := get_tree().change_scene_to_file(WIN_SCENE_PATH)
		if win_error != OK:
			push_error("LevelMenu: could not open the win screen (error %d)." % win_error)
			return
		DamageManager.finish_game()
		return

	var error := get_tree().change_scene_to_file(ITEM_CHANGE_SCENE_PATH)
	if error != OK:
		push_error("LevelMenu: could not open item selection (error %d)." % error)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("DEBUG_TOGGLE_PHYSICS") and DebugManager.debug_mode:
		_on_physics_pause_button_pressed()
		get_viewport().set_input_as_handled()
		return

	if get_tree().paused:
		return

	if has_started:
		return

	if event.is_action_pressed("rotate_item"):
		_rotate_action()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("select_item"):
		var global_mouse := get_global_mouse_position()
		if is_instance_valid(dragging_item) and not is_pointer_down:
			var clicked_item := map.get_item_at(global_mouse)
			if clicked_item != null:
				_cancel_equipped_item()
				start_dragging(clicked_item)
			else:
				is_pointer_down = true
				drag_gesture_started = false
				pointer_press_position = get_viewport().get_mouse_position()
			get_viewport().set_input_as_handled()
		elif not is_instance_valid(dragging_item) and map.is_point_inside(global_mouse):
			var clicked_placed_item := map.get_item_at(global_mouse)
			if clicked_placed_item != null:
				start_dragging(clicked_placed_item)
				get_viewport().set_input_as_handled()
			else:
				_deselect_item()
	elif event.is_action_released("select_item"):
		if is_pointer_down:
			var global_mouse := get_global_mouse_position()
			if is_instance_valid(dragging_item):
				if drag_gesture_started or not is_dragging_placed_item:
					_finish_drag(global_mouse)
				elif is_dragging_placed_item:
					map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
					var clicked := dragging_item
					dragging_item = null
					is_dragging_placed_item = false
					_select_item(clicked)
			is_pointer_down = false
			drag_gesture_started = false
	elif event.is_action_pressed("cancel_drag"):
		if is_instance_valid(dragging_item):
			_cancel_equipped_item()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(selected_item):
			_deselect_item()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and is_pointer_down:
		if not drag_gesture_started and event.position.distance_to(pointer_press_position) >= DRAG_THRESHOLD:
			drag_gesture_started = true

func _process(_delta: float) -> void:
	if get_tree().paused:
		return

	_update_map_outline_visibility()

	if is_instance_valid(dragging_item):
		_update_drag_preview(get_global_mouse_position())

	if DebugManager.debug_mode:
		debug_fps_counter.text = "FPS: %f\nPhysics Process: %f ms (%.2f %%)" % [
			Performance.get_monitor(Performance.TIME_FPS),
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000,
			(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) / (1.0 / Engine.physics_ticks_per_second)) * 100
		]
		_update_debug_player_info()
	_update_player_idle_timer(_delta)

func _update_map_outline_visibility() -> void:
	if has_started or map == null:
		map.hide_outline()
		_set_item_grid_visibility(false)
		return

	var should_show := (
		is_instance_valid(selected_item)
		or is_instance_valid(dragging_item)
	)
	if should_show:
		map.show_outline()
	else:
		map.hide_outline()
	_set_item_grid_visibility(should_show)

func _set_item_grid_visibility(show_grids: bool) -> void:
	for child in map.get_children():
		if not child is Item:
			continue
		if show_grids:
			child.show_placement_outline()
		else:
			child.hide_placement_outline()

func _update_player_idle_timer(delta: float) -> void:
	if (
		not has_started
		or idle_timeout_in_progress
		or debug_is_physics_paused
		or debug_physics_speed <= 0.0
	):
		return

	var player := _get_running_player()
	if not is_instance_valid(player) or not _is_player_stationary(player):
		player_idle_time = 0.0
		return

	player_idle_time += delta
	running_hud.time_label.visible = player_idle_time > 0.3
	running_hud.time_label.text = "%d" % ceil(PLAYER_IDLE_TIMEOUT - player_idle_time)
	if player_idle_time >= PLAYER_IDLE_TIMEOUT:
		_handle_player_idle_timeout()

func _get_running_player() -> Player:
	if map == null:
		return null
	for item in map.placed_items:
		if item is Player and is_instance_valid(item) and item.is_active:
			return item as Player
	return null

func _is_player_stationary(player: Player) -> bool:
	var found_body_part := false
	for child in player.get_children():
		if child is RigidBody2D:
			found_body_part = true
			var body_part := child as RigidBody2D
			if (
				absf(body_part.linear_velocity.x) >= PLAYER_IDLE_LINEAR_SPEED
				or absf(body_part.linear_velocity.y) >= PLAYER_IDLE_LINEAR_SPEED
			):
				return false
	return found_body_part

func _handle_player_idle_timeout() -> void:
	idle_timeout_in_progress = true
	_stop_run_physics()
	if level_completed and not sandbox_mode:
		_on_next_level_button_pressed()
	else:
		_on_restart_button_pressed()

func _stop_run_physics() -> void:
	for item in map.placed_items:
		if is_instance_valid(item):
			item.deactivate()
	for prop in get_tree().get_nodes_in_group("props"):
		if prop is Item:
			(prop as Item).deactivate()

func _update_debug_player_info() -> void:
	var player := _get_player()
	if not is_instance_valid(player):
		debug_player_body_info_label.text = "Player: Not in level"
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
	debug_player_body_info_label.text = "\n".join(lines)

func _get_player() -> Player:
	if is_instance_valid(dragging_item) and dragging_item is Player:
		return dragging_item as Player
	if is_instance_valid(selected_item) and selected_item is Player:
		return selected_item as Player
	for item in map.placed_items:
		if is_instance_valid(item) and item is Player:
			return item as Player
	for child in map.get_children():
		if is_instance_valid(child) and child is Player:
			return child as Player
	return null

func _update_drag_preview(global_mouse_pos: Vector2) -> void:
	if dragging_item == null:
		return

	drag_preview_mouse_position = global_mouse_pos
	var map_local_mouse := map.to_local(global_mouse_pos)
	var shape_size := dragging_item.get_grid_shape_size()
	var item_top_left := map_local_mouse - shape_size * map.CELL_SIZE * 0.5
	var target_origin := item_top_left / map.CELL_SIZE
	var target_cell := Vector2i(roundi(target_origin.x), roundi(target_origin.y))

	var placement: Dictionary = map.find_placement_at(dragging_item, target_origin)

	if placement.is_empty():
		dragging_item.grid_position = target_cell
		dragging_item.position = Vector2(target_cell) * map.CELL_SIZE
		dragging_item.set_placement_state(Item.PlacementState.UNPLACEABLE)
		return

	var target_rotation: int = placement["rotation"]
	dragging_item.set_orientation(target_rotation, map.CELL_SIZE)
	dragging_item.grid_position = placement["cell"]
	dragging_item.position = Vector2(dragging_item.grid_position) * map.CELL_SIZE
	dragging_item.set_placement_state(Item.PlacementState.PLACEABLE)

func _finish_drag(global_mouse_pos: Vector2) -> void:
	if dragging_item == null:
		return

	var dragged_item := dragging_item
	var was_placed_item := is_dragging_placed_item
	var map_local_mouse := map.to_local(global_mouse_pos)
	var shape_size := dragging_item.get_grid_shape_size()
	var item_top_left := map_local_mouse - shape_size * map.CELL_SIZE * 0.5
	var target_origin := item_top_left / map.CELL_SIZE
	var placement: Dictionary = map.find_placement_at(dragging_item, target_origin)

	if placement.is_empty():
		var invalid_target_cell := Vector2i(roundi(target_origin.x), roundi(target_origin.y))
		if was_placed_item and not (dragged_item is Player) and map.is_item_fully_outside_playable_area(
			invalid_target_cell, dragged_item.grid_shape
		):
			map.remove_item(dragged_item)
			_update_item_multipliers()
			_clear_drag_state()
		elif was_placed_item:
			map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
			dragging_item.set_placement_state(Item.PlacementState.PLACEABLE)
			_clear_drag_state()
		elif equipped_scene != null and map.is_point_inside(global_mouse_pos):
			_update_drag_preview(global_mouse_pos)
		else:
			_cancel_equipped_item()
		return

	var target_cell: Vector2i = placement["cell"]
	var target_rotation: int = placement["rotation"]
	if not map.place_item(dragged_item, target_cell, target_rotation):
		return
	_update_item_multipliers()

	if not was_placed_item and equipped_scene != null:
		_clear_drag_state()
		_spawn_equipped_preview()
	else:
		_clear_drag_state()

func _select_item_at_mouse(global_mouse_pos: Vector2) -> void:
	var item := map.get_item_at(global_mouse_pos)
	_select_item(item)

func _select_item(item: Item) -> void:
	if is_instance_valid(item) and item is Player:
		item = null

	if is_instance_valid(selected_item):
		selected_item.set_placement_state(Item.PlacementState.PLACEABLE)

	selected_item = item if is_instance_valid(item) else null
	if is_instance_valid(selected_item):
		selected_item.set_placement_state(Item.PlacementState.SELECTED)

	_update_action_buttons()

func _deselect_item() -> void:
	_select_item(null)

func _spawn_equipped_preview() -> void:
	if equipped_scene == null:
		return

	var item := equipped_scene.instantiate() as Item
	if item == null:
		push_error("Level: equipped scene is not an Item type.")
		_cancel_equipped_item()
		return

	if item_base_multipliers.has(equipped_scene.resource_path):
		item.base_multiplier = item_base_multipliers[equipped_scene.resource_path]

	map.add_child(item)
	start_dragging(item)

func _clear_drag_state() -> void:
	dragging_item = null
	is_dragging_placed_item = false
	is_pointer_down = false
	drag_gesture_started = false
	if equipped_scene == null:
		_set_equipped_spawner(null)
	_update_action_buttons()

func _cancel_equipped_item() -> void:
	if dragging_item != null and is_instance_valid(dragging_item):
		if is_dragging_placed_item:
			map.place_item(dragging_item, drag_original_cell, drag_original_rotation)
		else:
			dragging_item.queue_free()
	equipped_scene = null
	_set_equipped_spawner(null)
	_clear_drag_state()

func _set_equipped_spawner(spawner: ItemSpawner) -> void:
	if is_instance_valid(equipped_spawner):
		equipped_spawner.self_modulate = Color.WHITE
	equipped_spawner = spawner
	if is_instance_valid(equipped_spawner):
		equipped_spawner.self_modulate = Color(1.0, 0.8, 0.45)

func _delete_selected_item() -> void:
	if has_started or not is_instance_valid(selected_item) or selected_item is Player:
		return
	map.remove_item(selected_item)
	selected_item = null
	_update_item_multipliers()
	_update_action_buttons()

func _clear_placed_items() -> void:
	if has_started:
		return
	_deselect_item()
	map.clear_placed_items()
	_update_item_multipliers()
	_update_action_buttons()

func _rotate_action() -> void:
	if has_started:
		return
	if is_instance_valid(dragging_item) and dragging_item.can_rotate:
		_rotate_dragging_item()
	elif is_instance_valid(selected_item) and selected_item.can_rotate:
		_rotate_selected_item()

func _rotate_dragging_item() -> void:
	if not is_instance_valid(dragging_item) or not dragging_item.can_rotate:
		return
	dragging_item.rotate_shape(90, map.CELL_SIZE)
	_update_drag_preview(drag_preview_mouse_position)

func _rotate_selected_item() -> void:
	if not is_instance_valid(selected_item) or not selected_item.can_rotate:
		return
	var next_rot := map.find_next_valid_rotation(selected_item)
	if next_rot != selected_item.rotated:
		map.release_item(selected_item)
		selected_item.set_orientation(next_rot, map.CELL_SIZE)
		map.occupy_item(selected_item)

func _update_action_buttons() -> void:
	placement_hud.clear_grid_button_disable(self.has_started)
	placement_hud.start_button_disable(self.has_started or not _has_player())

func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		PhysicsServer2D.set_active(false)
		return

	if not DebugManager.debug_mode and not debug_is_physics_paused and debug_physics_speed >= 1.0:
		PhysicsServer2D.set_active(true)
		return

	if debug_is_physics_paused or debug_physics_speed <= 0.0:
		PhysicsServer2D.set_active(false)
		return

	if debug_physics_speed >= 1.0:
		PhysicsServer2D.set_active(true)
		debug_physics_step_accumulator = 0.0
		return

	debug_physics_step_accumulator += debug_physics_speed
	if debug_physics_step_accumulator >= 1.0:
		debug_physics_step_accumulator -= 1.0
		PhysicsServer2D.set_active(true)
	else:
		PhysicsServer2D.set_active(false)

func _exit_tree() -> void:
	PhysicsServer2D.set_active(true)

func _on_debug_mode_toggled(new_val: bool) -> void:
	debug_ui.visible = new_val
	if not new_val:
		PhysicsServer2D.set_active(true)

func _on_physics_pause_button_pressed() -> void:
	if debug_is_physics_paused or debug_physics_speed == 0.0:
		debug_is_physics_paused = false
		if debug_physics_speed == 0.0:
			debug_physics_speed = 1.0
			debug_physics_speed_slider.value = 1.0
	else:
		debug_is_physics_paused = true
	_update_physics_pause_ui()

func _on_physics_speed_slider_value_changed(val: float) -> void:
	debug_physics_speed = val
	debug_physics_speed_label.text = "Physics Speed: %.2f" % val
	if val > 0.0 and debug_is_physics_paused:
		debug_is_physics_paused = false
	_update_physics_pause_ui()

func _update_physics_pause_ui() -> void:
	if debug_is_physics_paused or debug_physics_speed == 0.0:
		debug_physics_pause_button.text = "Resume Physics"
	else:
		debug_physics_pause_button.text = "Pause Physics"
func _on_restart_button_pressed() -> void:
	if not sandbox_mode and not LevelManager.consume_level_restart():
		var lose_error := get_tree().change_scene_to_file(LOSE_SCENE_PATH)
		if lose_error != OK:
			push_error("LevelMenu: could not open the lose screen (error %d)." % lose_error)
		return

	if not sandbox_mode and LevelManager.restarts_used_this_level >= LevelManager.MAX_RESTARTS_PER_LEVEL:
		running_hud.set_restart_text("Desistir")
	DamageManager.reset_current_level()
	_restore_pre_run_placement()

func _restore_pre_run_placement() -> void:
	if pre_run_item_placements.is_empty():
		push_error("LevelMenu: no pre-run item placements are available to restore.")
		return

	for prop in get_tree().get_nodes_in_group("props"):
		if prop is Node2D:
			_restart_prop_scene(prop as Node2D)
		else:
			push_error("LevelMenu: prop in the 'props' group is not a Node2D.")

	for item in map.placed_items.duplicate():
		if not is_instance_valid(item):
			continue
		item.deactivate()
		map.unregister_item(item)
		if item.get_parent() == map:
			map.remove_child(item)
		item.queue_free()

	for placement in pre_run_item_placements:
		var item_scene: PackedScene = placement["scene"]
		var item_cell: Vector2i = placement["cell"]
		var item_rotation: int = placement["rotation"]
		var item := item_scene.instantiate() as Item
		if item == null:
			push_error("LevelMenu: a saved item scene did not instantiate an Item.")
			continue
		if item_base_multipliers.has(item_scene.resource_path):
			item.base_multiplier = item_base_multipliers[item_scene.resource_path]
		map.add_child(item)
		item.deactivate()
		if item is Player:
			item.took_damage.connect(_on_player_took_damage)
		if not map.place_item(item, item_cell, item_rotation):
			push_error("LevelMenu: could not restore item '%s' to its saved placement." % item.name)
			item.queue_free()

		_update_item_multipliers()
		has_started = false
	level_completed = false
	dragging_item = null
	selected_item = null
	equipped_scene = null
	_set_equipped_spawner(null)
	_clear_drag_state()
	if map.hide_on_start:
		map.hide_outline()
	current_rank = "-"
	rank_initialized = false
	_on_player_took_damage(0.0)
	running_hud.hide()
	placement_hud.show()
	_update_action_buttons()

func _restart_prop_scene(prop: Node2D) -> void:
	var parent := prop.get_parent()
	if parent == null:
		push_error("LevelMenu: prop '%s' has no parent to restart under." % prop.name)
		return
	if prop.scene_file_path.is_empty():
		push_error("LevelMenu: prop '%s' has no source scene to restart from." % prop.name)
		return

	var prop_scene := ResourceLoader.load(prop.scene_file_path) as PackedScene
	if prop_scene == null:
		push_error("LevelMenu: could not load the scene for prop '%s'." % prop.name)
		return
	var replacement := prop_scene.instantiate() as Node2D
	if replacement == null:
		push_error("LevelMenu: scene for prop '%s' did not instantiate a Node2D." % prop.name)
		return

	var sibling_index := prop.get_index()
	replacement.name = prop.name
	replacement.transform = prop.transform
	parent.remove_child(prop)
	prop.queue_free()
	parent.add_child(replacement)
	parent.move_child(replacement, sibling_index)

func open_options():
	get_tree().paused = true
	options_menu.open()

func close_options():
	if options_menu.menu_level == 0:
		get_tree().paused = false
	options_menu.close()

func back_to_main_menu():
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
	if error != OK:
		push_error("LevelMenu: could not open the main menu (error %d)." % error)
