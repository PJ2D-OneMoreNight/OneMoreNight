extends Node2D

const ItemBase = preload("res://src/items/item.gd")
const PlacementLogic = preload("res://src/map/grid_placement.gd")
const LevelConfigData = preload("res://src/map/level_configs.gd")
const DRAG_THRESHOLD: float = 8.0

var item_scenes: Array[PackedScene] = [
	preload("res://src/items/garlic.tscn")
]
var max_grid_size = Vector2i(3, 3)
var cell_square_size: float = 64.0

var level_configs: Dictionary = LevelConfigData.LEVELS
var grid_placement: PlacementLogic = PlacementLogic.new()

var current_level = 1
var current_tiles: Array = []
var rows: int = 0 
var cols: int = 0
var pointer_down_on_item := false
var drag_gesture_started := false
var pointer_press_position := Vector2.ZERO
var drag_preview_mouse_position := Vector2.ZERO
var dragging_item: ItemBase
var selected_item: ItemBase
var placed_items: Array[ItemBase] = []

@onready var garlic_icon: TextureRect = $CanvasLayer/GarlicIcon
@onready var delete_button: Button = $CanvasLayer/DeleteButton
@onready var rotate_button: Button = $CanvasLayer/RotateButton

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if item_scenes.is_empty():
		garlic_icon.hide()
	else:
		var icon_item := item_scenes[0].instantiate() as ItemBase
		if icon_item != null:
			garlic_icon.texture = icon_item.icon_texture
			icon_item.free()

	load_level(current_level)
	delete_button.pressed.connect(_delete_selected_item)
	rotate_button.pressed.connect(_rotate_dragging_item)
	_update_action_buttons()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_rotate_dragging_item()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var mouse_position := to_local(get_global_mouse_position())
			var point_is_inside_grid := Rect2(
				Vector2.ZERO,
				Vector2(cols, rows) * cell_square_size
			).has_point(mouse_position)
			if dragging_item != null and point_is_inside_grid and not pointer_down_on_item:
				_finish_drag(mouse_position)
				get_viewport().set_input_as_handled()
			elif not pointer_down_on_item and garlic_icon.get_global_rect().has_point(event.position):
				pointer_down_on_item = true
				drag_gesture_started = false
				pointer_press_position = event.position
				get_viewport().set_input_as_handled()
			elif dragging_item == null and point_is_inside_grid:
				_select_item_at_mouse()
		elif pointer_down_on_item:
			if dragging_item != null:
				if not rotate_button.get_global_rect().has_point(event.position):
					_finish_drag(to_local(get_global_mouse_position()))
			elif not drag_gesture_started:
				pointer_down_on_item = false
				_start_drag()
			pointer_down_on_item = false
			drag_gesture_started = false
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and pointer_down_on_item:
		if not drag_gesture_started and event.position.distance_to(pointer_press_position) >= DRAG_THRESHOLD:
			drag_gesture_started = true
		if dragging_item == null and drag_gesture_started:
			var mouse_position := to_local(get_global_mouse_position())
			if _is_inside_grid(mouse_position):
				_start_drag()
			get_viewport().set_input_as_handled()

func _select_item_at_mouse() -> void:
	var mouse_position := to_local(get_global_mouse_position())
	var mouse_cell := Vector2i(
		floori(mouse_position.x / cell_square_size),
		floori(mouse_position.y / cell_square_size)
	)
	var next_selection: ItemBase

	for item in placed_items:
		var relative_cell := mouse_cell - item.grid_position
		if relative_cell.x < 0 or relative_cell.y < 0:
			continue
		if relative_cell.y >= item.grid_shape.size():
			continue
		if relative_cell.x >= item.grid_shape[relative_cell.y].size():
			continue
		if item.grid_shape[relative_cell.y][relative_cell.x] == 1:
			next_selection = item
			break

	if selected_item != null:
		selected_item.modulate = Color.WHITE
	selected_item = next_selection
	if selected_item != null:
		selected_item.modulate = Color(1.0, 0.8, 0.45)
	_update_action_buttons()
	queue_redraw()

func _update_action_buttons() -> void:
	var has_selection := selected_item != null
	delete_button.disabled = not has_selection
	rotate_button.disabled = dragging_item == null

func _delete_selected_item() -> void:
	if selected_item == null:
		return

	grid_placement.release(selected_item, selected_item.grid_shape)
	placed_items.erase(selected_item)
	selected_item.queue_free()
	selected_item = null
	_update_action_buttons()
	queue_redraw()

func _rotate_dragging_item() -> void:
	if dragging_item == null:
		return

	dragging_item.rotate_shape(90, cell_square_size)
	_update_drag_preview(drag_preview_mouse_position)

func _start_drag() -> void:
	if item_scenes.is_empty():
		return

	dragging_item = ItemBase.create_item(item_scenes[0], self, [])
	if dragging_item == null:
		return

	dragging_item.z_index = 10
	dragging_item.modulate = Color(1, 1, 1, 0.85)
	_update_action_buttons()
	_update_drag_preview(to_local(get_global_mouse_position()))

func _finish_drag(mouse_position: Vector2) -> void:
	if not _is_inside_grid(mouse_position):
		dragging_item.queue_free()
		dragging_item = null
		_update_action_buttons()
		return

	var shape_size := Vector2(dragging_item.grid_shape[0].size(), dragging_item.grid_shape.size())
	var item_top_left := mouse_position - shape_size * cell_square_size * 0.5
	var target_origin := item_top_left / cell_square_size
	var placement: Dictionary = grid_placement.find_nearest_placement(dragging_item, target_origin)

	if placement.is_empty():
		dragging_item.queue_free()
		dragging_item = null
		_update_action_buttons()
		return

	var closest_cell: Vector2i = placement["cell"]
	var target_rotation: int = placement["rotation"]
	dragging_item.set_orientation(target_rotation, cell_square_size)
	dragging_item.grid_position = closest_cell
	dragging_item.position = Vector2(closest_cell) * cell_square_size
	dragging_item.z_index = 0
	dragging_item.modulate = Color.WHITE
	placed_items.append(dragging_item)
	grid_placement.occupy(dragging_item)
	dragging_item = null
	_update_action_buttons()

func load_level(level_number: int):
	if not level_configs.has(level_number):
		print("esse nível não existe")
		return 
	clear_current_grid()
	
	var matrix_data: Array = level_configs[level_number]
	var check_rows: int = matrix_data.size()
	var check_cols: int = matrix_data[0].size() if check_rows > 0 else 0
	
	if check_cols > max_grid_size.x or check_rows > max_grid_size.y:
		print("mal formato no nível ", level_number)
		return
	if not grid_placement.configure(matrix_data):
		print("tiles inválidos no nível ", level_number)
		return
	
	current_tiles = matrix_data.duplicate(true)
	rows = check_rows
	cols = check_cols
	
	queue_redraw()


func clear_current_grid():
	current_tiles.clear()
	grid_placement.clear()
	rows = 0
	cols = 0
	queue_redraw()

func _draw() -> void:
	if current_tiles.is_empty():
		return
	
	draw_rect(
		Rect2(Vector2.ZERO, Vector2(cols, rows) * cell_square_size),
		Color(0.4, 0.5, 0.6),
		false,
		2.0
	)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	if dragging_item == null or not pointer_down_on_item:
		return

	_update_drag_preview(to_local(get_global_mouse_position()))

func _update_drag_preview(mouse_position: Vector2) -> void:
	drag_preview_mouse_position = mouse_position
	if pointer_down_on_item and not _is_inside_grid(mouse_position):
		dragging_item.queue_free()
		dragging_item = null
		_update_action_buttons()
		return

	var shape_size := Vector2(dragging_item.grid_shape[0].size(), dragging_item.grid_shape.size())
	var item_top_left := mouse_position - shape_size * cell_square_size * 0.5
	var target_origin := item_top_left / cell_square_size
	var placement: Dictionary = grid_placement.find_nearest_placement(dragging_item, target_origin)

	if placement.is_empty():
		dragging_item.position = item_top_left
		dragging_item.modulate = Color(1.0, 0.85, 0.2, 0.85)
		return

	var target_rotation: int = placement["rotation"]
	dragging_item.set_orientation(target_rotation, cell_square_size)
	dragging_item.grid_position = placement["cell"]
	dragging_item.position = Vector2(dragging_item.grid_position) * cell_square_size
	dragging_item.modulate = Color(1.0, 1.0, 1.0, 0.85)

func _is_inside_grid(position: Vector2) -> bool:
	return Rect2(Vector2.ZERO, Vector2(cols, rows) * cell_square_size).has_point(position)
