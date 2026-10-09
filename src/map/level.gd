class_name Level extends Node2D

const DRAG_THRESHOLD: float = 8.0

@onready var map: Map = $Map
@onready var hud: CanvasLayer = $HUD
@onready var delete_button: Button = $HUD/Control/VBoxContainer2/DeleteButton
@onready var rotate_button: Button = $HUD/Control/VBoxContainer2/RotateButton
@onready var clear_grid_button: Button = $HUD/Control/VBoxContainer2/ClearGridButton
@onready var player_spawner: Sprite2D = $HUD/Control/Player_spawner

var player: Player = null
var dragging_item: Item = null
var selected_item: Item = null

var pointer_down_on_spawner := false
var drag_gesture_started := false
var pointer_press_position := Vector2.ZERO
var drag_preview_mouse_position := Vector2.ZERO

func _ready() -> void:
	delete_button.pressed.connect(_delete_selected_item)
	rotate_button.pressed.connect(_rotate_action)
	clear_grid_button.pressed.connect(_clear_placed_items)
	_connect_item_spawners()
	_update_action_buttons()

func _connect_item_spawners() -> void:
	for child in hud.find_children("*", "", true, false):
		if child is ItemSpawner:
			child.item_spawned.connect(_on_item_spawner_spawned)

func _on_item_spawner_spawned(item: Item) -> void:
	if dragging_item != null and is_instance_valid(dragging_item):
		dragging_item.queue_free()

	_deselect_item()
	dragging_item = item
	dragging_item.z_index = 10
	dragging_item.modulate = Color(1.0, 1.0, 1.0, 0.85)
	pointer_down_on_spawner = true
	drag_gesture_started = false
	pointer_press_position = get_viewport().get_mouse_position()
	_update_action_buttons()
	_update_drag_preview(get_global_mouse_position())

func start() -> void:
	hud.hide()
	if player != null:
		player.enable()
	if dragging_item != null and is_instance_valid(dragging_item):
		dragging_item.queue_free()
		dragging_item = null

func _on_start_button_pressed() -> void:
	start()
	player_spawner.enabled = false

func _on_player_spawner_spawned_player(pl: Player) -> void:
	player = pl

func _on_player_spawner_dispawned_player() -> void:
	player = null

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_rotate_action()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var global_mouse := get_global_mouse_position()
			if dragging_item != null and not pointer_down_on_spawner:
				_finish_drag(global_mouse)
				get_viewport().set_input_as_handled()
			elif dragging_item == null and map.is_point_inside(global_mouse):
				_select_item_at_mouse(global_mouse)
		else:
			if pointer_down_on_spawner:
				var global_mouse := get_global_mouse_position()
				if dragging_item != null and drag_gesture_started:
					_finish_drag(global_mouse)
				pointer_down_on_spawner = false
				drag_gesture_started = false
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if dragging_item != null:
			dragging_item.queue_free()
			dragging_item = null
			pointer_down_on_spawner = false
			drag_gesture_started = false
			_update_action_buttons()
			get_viewport().set_input_as_handled()
		elif selected_item != null:
			_deselect_item()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and pointer_down_on_spawner:
		if not drag_gesture_started and event.position.distance_to(pointer_press_position) >= DRAG_THRESHOLD:
			drag_gesture_started = true

func _process(_delta: float) -> void:
	if dragging_item != null:
		_update_drag_preview(get_global_mouse_position())

func _update_drag_preview(global_mouse_pos: Vector2) -> void:
	if dragging_item == null:
		return

	drag_preview_mouse_position = global_mouse_pos
	var map_local_mouse := map.to_local(global_mouse_pos)
	var shape_size := Vector2(dragging_item.grid_shape[0].size(), dragging_item.grid_shape.size())
	var item_top_left := map_local_mouse - shape_size * map.CELL_SIZE * 0.5
	var target_origin := item_top_left / map.CELL_SIZE
	var target_cell := Vector2i(roundi(target_origin.x), roundi(target_origin.y))

	var placement: Dictionary = map.find_placement_at(dragging_item, target_origin)

	if placement.is_empty():
		dragging_item.grid_position = target_cell
		dragging_item.position = Vector2(target_cell) * map.CELL_SIZE
		dragging_item.modulate = Color(1.0, 0.15, 0.15, 0.85)
		return

	var target_rotation: int = placement["rotation"]
	dragging_item.set_orientation(target_rotation, map.CELL_SIZE)
	dragging_item.grid_position = placement["cell"]
	dragging_item.position = Vector2(dragging_item.grid_position) * map.CELL_SIZE
	dragging_item.modulate = Color(1.0, 1.0, 1.0, 0.85)

func _finish_drag(global_mouse_pos: Vector2) -> void:
	if dragging_item == null:
		return

	var map_local_mouse := map.to_local(global_mouse_pos)
	var shape_size := Vector2(dragging_item.grid_shape[0].size(), dragging_item.grid_shape.size())
	var item_top_left := map_local_mouse - shape_size * map.CELL_SIZE * 0.5
	var target_origin := item_top_left / map.CELL_SIZE
	var placement: Dictionary = map.find_placement_at(dragging_item, target_origin)

	if placement.is_empty():
		dragging_item.queue_free()
		dragging_item = null
		_update_action_buttons()
		return

	var target_cell: Vector2i = placement["cell"]
	var target_rotation: int = placement["rotation"]
	map.place_item(dragging_item, target_cell, target_rotation)
	dragging_item = null
	_update_action_buttons()

func _select_item_at_mouse(global_mouse_pos: Vector2) -> void:
	var item := map.get_item_at(global_mouse_pos)
	_select_item(item)

func _select_item(item: Item) -> void:
	if selected_item != null and is_instance_valid(selected_item):
		selected_item.modulate = Color.WHITE

	selected_item = item
	if selected_item != null and is_instance_valid(selected_item):
		selected_item.modulate = Color(1.0, 0.8, 0.45)

	_update_action_buttons()

func _deselect_item() -> void:
	_select_item(null)

func _delete_selected_item() -> void:
	if selected_item == null:
		return
	map.remove_item(selected_item)
	selected_item = null
	_update_action_buttons()

func _clear_placed_items() -> void:
	_deselect_item()
	map.clear_placed_items()
	_update_action_buttons()

func _rotate_action() -> void:
	if dragging_item != null:
		_rotate_dragging_item()
	elif selected_item != null:
		_rotate_selected_item()

func _rotate_dragging_item() -> void:
	if dragging_item == null:
		return
	dragging_item.rotate_shape(90, map.CELL_SIZE)
	_update_drag_preview(drag_preview_mouse_position)

func _rotate_selected_item() -> void:
	if selected_item == null:
		return
	var next_rot := map.find_next_valid_rotation(selected_item)
	if next_rot != selected_item.rotated:
		map.release_item(selected_item)
		selected_item.set_orientation(next_rot, map.CELL_SIZE)
		map.occupy_item(selected_item)

func _update_action_buttons() -> void:
	var has_selection := selected_item != null
	delete_button.disabled = not has_selection
	rotate_button.disabled = dragging_item == null and not has_selection
