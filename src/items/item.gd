class_name Item
extends Node2D

signal durability_changed(current_durability: int)
signal broken

@export var grid_shape: Array = [
	[1, 1, 1],
	[1, 1, 1],
	[1, 1, 0]
]
@export_range(0, 100000, 1) var durability: int = 100
@export var icon_texture: Texture2D
var grid_position: Vector2i = Vector2i.ZERO

func set_grid_shape(shape: Array) -> bool:
	if not _is_valid_grid_shape(shape):
		push_error("A forma da grid deve ser uma matriz retangular não vazia de 0 e 1.")
		return false

	grid_shape = shape.duplicate(true)
	return true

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
	var rotated_shape: Array = []
	var old_height: int = grid_shape.size()
	var old_width: int = grid_shape[0].size()

	for new_row in range(old_width):
		var row: Array = []
		for old_row in range(old_height - 1, -1, -1):
			row.append(grid_shape[old_row][new_row])
		rotated_shape.append(row)

	return rotated_shape

func rotate_visual_clockwise(previous_shape: Array, cell_size: float) -> void:
	var old_height := previous_shape.size()
	for child in get_children():
		if child is Node2D:
			child.position = Vector2(old_height * cell_size - child.position.y, child.position.x)
			child.rotation += PI * 0.5

static func create_item(
	item_scene: PackedScene,
	parent: Node,
	shape: Array,
	starting_durability: int = 100
) -> Item:
	if item_scene == null or parent == null:
		push_error("A cena do item e o nó pai são obrigatórios.")
		return null
	if not _is_valid_grid_shape(shape):
		push_error("A forma da grid deve ser uma matriz retangular não vazia de 0 e 1.")
		return null

	var instance := item_scene.instantiate()
	var item := instance as Item
	if item == null:
		instance.free()
		push_error("A raiz da cena tem de herdar de Item.")
		return null

	item.grid_shape = shape.duplicate(true)
	item.durability = maxi(0, starting_durability)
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
