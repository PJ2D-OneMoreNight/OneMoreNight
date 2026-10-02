extends RefCounted

const ItemBase = preload("res://src/items/item.gd")
const TileDefinitions = preload("res://src/map/tiles.gd")

var tile_codes: Array = []
var occupied_cells: Dictionary = {}
var rows: int = 0
var columns: int = 0

func configure(level_tiles: Array) -> bool:
	if level_tiles.is_empty():
		return false

	var expected_columns := -1
	for row_data in level_tiles:
		if not row_data is Array or row_data.is_empty():
			return false
		if expected_columns == -1:
			expected_columns = row_data.size()
		elif row_data.size() != expected_columns:
			return false

		for tile_code in row_data:
			if TileDefinitions.get_data(str(tile_code)).is_empty():
				return false

	tile_codes = level_tiles.duplicate(true)
	rows = tile_codes.size()
	columns = expected_columns
	occupied_cells.clear()
	return true

func clear() -> void:
	tile_codes.clear()
	occupied_cells.clear()
	rows = 0
	columns = 0

func find_nearest_placement(item: ItemBase, target_origin: Vector2) -> Dictionary:
	var best_cell := Vector2i(-1, -1)
	var best_rotation := item.rotated
	var best_distance: float = INF
	var rotations_to_test: Array[int] = []

	if item.wall_only:
		for raw_rotation in [item.rotated, 0, 90, 180, 270]:
			var candidate_rotation: int = posmod(int(raw_rotation), 360)
			if not rotations_to_test.has(candidate_rotation):
				rotations_to_test.append(candidate_rotation)
	else:
		rotations_to_test.append(item.rotated)

	for row in range(rows):
		for column in range(columns):
			var candidate_cell := Vector2i(column, row)
			for candidate_rotation in rotations_to_test:
				var candidate_shape: Array = item.get_grid_shape_for_rotation(candidate_rotation)
				if not can_place(item, candidate_cell, candidate_rotation, candidate_shape):
					continue

				var distance: float = Vector2(candidate_cell).distance_squared_to(target_origin)
				if distance < best_distance:
					best_cell = candidate_cell
					best_rotation = candidate_rotation
					best_distance = distance

	if best_cell.x < 0:
		return {}
	return {"cell": best_cell, "rotation": best_rotation}

func find_next_valid_rotation(item: ItemBase, origin: Vector2i) -> int:
	for step in range(1, 5):
		var candidate_rotation: int = posmod(item.rotated + step * 90, 360)
		var candidate_shape: Array = item.get_grid_shape_for_rotation(candidate_rotation)
		if can_place(item, origin, candidate_rotation, candidate_shape, item):
			return candidate_rotation

	return item.rotated

func can_place(
	item: ItemBase,
	origin: Vector2i,
	item_rotation: int,
	shape: Array,
	ignored_item: ItemBase = null
) -> bool:
	for row in range(shape.size()):
		for column in range(shape[row].size()):
			if shape[row][column] == 0:
				continue

			var cell := origin + Vector2i(column, row)
			if cell.x < 0 or cell.x >= columns or cell.y < 0 or cell.y >= rows:
				return false

			var tile_code: String = str(tile_codes[cell.y][cell.x])
			var tile_data: Dictionary = TileDefinitions.get_data(tile_code)
			if not tile_data["playable"]:
				return false
			if item.wall_only:
				var tile_rotations: Array = tile_data["rotations"]
				if not tile_data["wall"] or not tile_rotations.has(item_rotation):
					return false
			if occupied_cells.has(cell) and occupied_cells[cell] != ignored_item:
				return false

	return true

func occupy(item: ItemBase) -> void:
	for row in range(item.grid_shape.size()):
		for column in range(item.grid_shape[row].size()):
			if item.grid_shape[row][column] == 1:
				occupied_cells[item.grid_position + Vector2i(column, row)] = item

func release(item: ItemBase, shape: Array) -> void:
	for row in range(shape.size()):
		for column in range(shape[row].size()):
			if shape[row][column] == 1:
				var cell := item.grid_position + Vector2i(column, row)
				if occupied_cells.get(cell) == item:
					occupied_cells.erase(cell)