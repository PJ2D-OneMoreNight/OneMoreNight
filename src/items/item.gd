class_name Item
extends Node2D

signal durability_changed(current_durability: int)
signal broken

@export var grid_shape: Array = [
	[1]
]
@export_range(0, 270, 90) var rotated: int = 0
@export var durability: int = 100
@export var icon_texture: Texture2D
@export var wall_only: bool = false
var grid_position: Vector2i = Vector2i.ZERO

func _ready() -> void:
	_fit_visuals_to_grid(64.0)
	

func set_grid_shape(shape: Array) -> bool:
	if not _is_valid_grid_shape(shape):
		push_error("A forma da grid deve ser uma matriz retangular não vazia de 0 e 1.")
		return false

	grid_shape = shape.duplicate(true)
	_fit_visuals_to_grid(64.0)
	return true

func _fit_visuals_to_grid(cell_size: float) -> void:
	if grid_shape.is_empty():
		return

	var grid_pixel_size := Vector2(grid_shape[0].size(), grid_shape.size()) * cell_size
	for child in get_children():
		if not child is Sprite2D or child.texture == null:
			continue

		var texture_size: Vector2 = child.texture.get_size()
		if texture_size.x <= 0.0 or texture_size.y <= 0.0:
			continue

		child.position = grid_pixel_size * 0.5
		child.scale = grid_pixel_size / texture_size

func rotate_shape(amount: int = 90, cell_size: float = 64.0) -> void:
	set_orientation(rotated + amount, cell_size)

func lose_durability(amount: int = 1) -> int:
	if amount <= 0:
		return durability

	var previous_durability := durability
	durability = maxi(0, durability - amount)
	if durability != previous_durability:
		durability_changed.emit(durability)
		if durability == 0:
			broken.emit()

	return durability

func create_ui_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = icon_texture
	icon.custom_minimum_size = Vector2(64, 64)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon

func get_rotated_grid_shape() -> Array:
	return get_grid_shape_for_rotation(rotated + 90)

func get_grid_shape_for_rotation(target_rotation: int) -> Array:
	var result: Array = grid_shape.duplicate(true)
	var rotation_steps: int = int(posmod(target_rotation - rotated, 360) / 90.0)
	for _step in range(rotation_steps):
		result = _rotate_shape_clockwise(result)
	return result

func set_orientation(target_rotation: int, cell_size: float) -> void:
	var normalized_rotation: int = posmod(target_rotation, 360)
	var rotation_steps: int = int(posmod(normalized_rotation - rotated, 360) / 90.0)
	for _step in range(rotation_steps):
		var previous_shape: Array = grid_shape
		grid_shape = _rotate_shape_clockwise(grid_shape)
		rotate_visual_clockwise(previous_shape, cell_size)
	rotated = normalized_rotation

func _rotate_shape_clockwise(shape: Array) -> Array:
	var rotated_shape: Array = []
	var old_height: int = shape.size()
	var old_width: int = shape[0].size()
	for new_row in range(old_width):
		var row: Array = []
		for old_row in range(old_height - 1, -1, -1):
			row.append(shape[old_row][new_row])
		rotated_shape.append(row)
	return rotated_shape

func rotate_visual_clockwise(previous_shape: Array, cell_size: float) -> void:
	var old_height: int = previous_shape.size()
	for child in get_children():
		if child is Node2D:
			child.position = Vector2(old_height * cell_size - child.position.y, child.position.x)
			child.rotation += PI * 0.5

static func create_item(
	item_scene: PackedScene,
	parent: Node,
	shape: Array = [],
	starting_durability: int = -1
) -> Item:
	if item_scene == null or parent == null:
		push_error("A cena do item e o nó pai são obrigatórios.")
		return null

	var instance := item_scene.instantiate()
	var item := instance as Item
	if item == null:
		instance.free()
		push_error("A raiz da cena tem de herdar de Item.")
		return null

	if not shape.is_empty():
		if not _is_valid_grid_shape(shape):
			item.free()
			push_error("A forma da grid deve ser uma matriz retangular não vazia de 0 e 1.")
			return null
		item.grid_shape = shape.duplicate(true)
	if starting_durability >= 0:
		item.durability = starting_durability

	if not _is_valid_grid_shape(item.grid_shape):
		item.free()
		push_error("A forma da grid do item deve ser uma matriz retangular não vazia de 0 e 1.")
		return null

	parent.add_child(item)
	return item

static func _is_valid_grid_shape(shape: Array) -> bool:
	if shape.is_empty():
		return false

	var column_count := -1
	for row in shape:
		if not row is Array or row.is_empty():
			return false
		if column_count == -1:
			column_count = row.size()
		elif row.size() != column_count:
			return false

		for cell in row:
			if cell != 0 and cell != 1:
				return false

	return column_count > 0
