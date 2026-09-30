extends Node2D

const ItemBase = preload("res://src/items/item.gd")
const GARLIC_SCENE: PackedScene = preload("res://src/items/garlic.tscn")
const DRAG_THRESHOLD: float = 8.0

var max_grid_size = Vector2i(3, 3)

var cell_square_size: float = 64.0

var level_configs = {
	1: [
		[1,1,1],
		[1,1,1],
		[1,1,0]
	]
}

var current_level = 1
var current_matrix = []
var rows: int = 0 
var cols: int = 0
var pointer_down_on_garlic := false
var pointer_press_position := Vector2.ZERO
var dragging_item: ItemBase
var selected_item: ItemBase
var placed_items: Array[ItemBase] = []
var occupied_cells: Dictionary = {}

@onready var garlic_icon: TextureRect = $CanvasLayer/GarlicIcon
@onready var delete_button: Button = $CanvasLayer/DeleteButton
@onready var rotate_button: Button = $CanvasLayer/RotateButton

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	load_level(current_level)
	delete_button.pressed.connect(_delete_selected_item)
	rotate_button.pressed.connect(_rotate_selected_item)
	_update_action_buttons()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if not pointer_down_on_garlic and garlic_icon.get_global_rect().has_point(event.position):
				pointer_down_on_garlic = true
				pointer_press_position = event.position
				get_viewport().set_input_as_handled()
			elif Rect2(Vector2.ZERO, Vector2(cols, rows) * cell_square_size).has_point(to_local(get_global_mouse_position())):
				_select_item_at_mouse()
		elif pointer_down_on_garlic:
			if dragging_item != null:
				_finish_drag(to_local(get_global_mouse_position()))
			pointer_down_on_garlic = false
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and pointer_down_on_garlic and dragging_item == null:
		if event.position.distance_to(pointer_press_position) >= DRAG_THRESHOLD:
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
	rotate_button.disabled = not has_selection

func _delete_selected_item() -> void:
	if selected_item == null:
		return

	_release_item_cells(selected_item, selected_item.grid_shape)
	placed_items.erase(selected_item)
	selected_item.queue_free()
	selected_item = null
	_update_action_buttons()
	queue_redraw()

func _rotate_selected_item() -> void:
	if selected_item == null:
		return

	var previous_shape: Array = selected_item.grid_shape
	var rotated_shape: Array = selected_item.get_rotated_grid_shape()
	selected_item.grid_shape = rotated_shape
	if not _can_place_item(selected_item, selected_item.grid_position, selected_item):
		selected_item.grid_shape = previous_shape
		return

	_release_item_cells(selected_item, previous_shape)
	selected_item.rotate_visual_clockwise(previous_shape, cell_square_size)
	_occupy_item_cells(selected_item)
	queue_redraw()

func _start_drag() -> void:
	dragging_item = ItemBase.create_item(GARLIC_SCENE, self, [[1]], 1)
	if dragging_item == null:
		return

	dragging_item.z_index = 10
	dragging_item.modulate = Color(1, 1, 1, 0.85)
	var shape_size := Vector2(dragging_item.grid_shape[0].size(), dragging_item.grid_shape.size())
	dragging_item.position = to_local(get_global_mouse_position()) - shape_size * cell_square_size * 0.5

func _finish_drag(mouse_position: Vector2) -> void:
	var shape_size := Vector2(dragging_item.grid_shape[0].size(), dragging_item.grid_shape.size())
	var item_top_left := mouse_position - shape_size * cell_square_size * 0.5
	var target_origin := item_top_left / cell_square_size
	var closest_cell: Vector2i = _find_closest_valid_cell(dragging_item, target_origin)

	if closest_cell.x < 0:
		dragging_item.queue_free()
		dragging_item = null
		return

	dragging_item.grid_position = closest_cell
	dragging_item.position = Vector2(closest_cell) * cell_square_size
	dragging_item.z_index = 0
	dragging_item.modulate = Color.WHITE
	placed_items.append(dragging_item)
	_occupy_item_cells(dragging_item)
	dragging_item = null

func _find_closest_valid_cell(item: ItemBase, target_origin: Vector2) -> Vector2i:
	var closest_cell := Vector2i(-1, -1)
	var closest_distance: float = INF

	for row in range(rows):
		for column in range(cols):
			var candidate := Vector2i(column, row)
			if not _can_place_item(item, candidate):
				continue

			var distance: float = Vector2(candidate).distance_squared_to(target_origin)
			if distance < closest_distance:
				closest_cell = candidate
				closest_distance = distance

	return closest_cell

func _can_place_item(item: ItemBase, origin: Vector2i, ignored_item: ItemBase = null) -> bool:
	for row in range(item.grid_shape.size()):
		for column in range(item.grid_shape[row].size()):
			if item.grid_shape[row][column] == 0:
				continue

			var cell := origin + Vector2i(column, row)
			if cell.x < 0 or cell.x >= cols or cell.y < 0 or cell.y >= rows:
				return false
			if current_matrix[cell.y][cell.x] == 0:
				return false
			if occupied_cells.has(cell) and occupied_cells[cell] != ignored_item:
				return false

	return true

func _occupy_item_cells(item: ItemBase) -> void:
	for row in range(item.grid_shape.size()):
		for column in range(item.grid_shape[row].size()):
			if item.grid_shape[row][column] == 1:
				occupied_cells[item.grid_position + Vector2i(column, row)] = item

func _release_item_cells(item: ItemBase, shape: Array) -> void:
	for row in range(shape.size()):
		for column in range(shape[row].size()):
			if shape[row][column] == 1:
				var cell := item.grid_position + Vector2i(column, row)
				if occupied_cells.get(cell) == item:
					occupied_cells.erase(cell)

func load_level(level_number: int):
	if not level_configs.has(level_number):
		print("esse nível não existe")
		return 
	clear_current_grid()
	
	var matrix_data = level_configs[level_number]
	var check_rows = matrix_data.size()
	var check_cols = matrix_data[0].size() if check_rows > 0 else 0
	
	if check_cols > max_grid_size.x or check_rows > max_grid_size.y:
		print("mal formato no nível ", level_number)
		return
	
	# Se passar na validação, carregamos o nível
	current_matrix = matrix_data
	rows = check_rows
	cols = check_cols
	
	queue_redraw()


func clear_current_grid():
	current_matrix = []
	rows = 0
	cols = 0
	queue_redraw()
	pass

func _draw() -> void:
	if current_matrix.is_empty():
		return
	
	draw_rect(
		Rect2(Vector2.ZERO, Vector2(cols, rows) * cell_square_size),
		Color(0.4, 0.5, 0.6),
		false,
		2.0
	)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if dragging_item == null:
		return

	var shape_size := Vector2(dragging_item.grid_shape[0].size(), dragging_item.grid_shape.size())
	var mouse_position := to_local(get_global_mouse_position())
	dragging_item.position = mouse_position - shape_size * cell_square_size * 0.5
