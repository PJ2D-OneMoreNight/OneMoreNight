extends RefCounted

const ItemBase = preload("res://src/items/item.gd")
const TileDefinitions = preload("res://src/map/tiles.gd")

var tile_codes: Array = []
var occupancy_grid: Array = []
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
	occupancy_grid.clear()
	for _row in range(rows):
		var occupancy_row: Array = []
		for _column in range(columns):
			occupancy_row.append(null)
		occupancy_grid.append(occupancy_row)
	return true

func clear() -> void:
	tile_codes.clear()
	occupancy_grid.clear()
	rows = 0
	columns = 0

func find_nearest_placement(item: ItemBase, target_origin: Vector2) -> Dictionary:
	var best_cell := Vector2i(-1, -1)
	var best_rotation: int = item.rotated
	var best_distance: float = INF
	var rotations_to_test: Array[int] = [item.rotated]
	if item.wall_only:
		for candidate_rotation in [0, 90, 180, 270]:
			var rotation: int = int(candidate_rotation)
			if not rotations_to_test.has(rotation):
				rotations_to_test.append(rotation)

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
			if item.wall_only and _is_wall_contact_cell(row, column, shape, item_rotation):
				var tile_rotations: Array = tile_data["rotations"]
				if not tile_data["wall"] or not tile_rotations.has(item_rotation):
					return false
			var occupying_item: ItemBase = occupancy_grid[cell.y][cell.x]
			if occupying_item != null and occupying_item != ignored_item:
				return false

	return true

func _is_wall_contact_cell(row: int, column: int, shape: Array, item_rotation: int) -> bool:
	match posmod(item_rotation, 360):
		0:
			return row == shape.size() - 1
		90:
			return column == 0
		180:
			return row == 0
		270:
			return column == shape[0].size() - 1
	return false

func occupy(item: ItemBase) -> void:
	for row in range(item.grid_shape.size()):
		for column in range(item.grid_shape[row].size()):
			if item.grid_shape[row][column] == 1:
				var cell := item.grid_position + Vector2i(column, row)
				occupancy_grid[cell.y][cell.x] = item

func release(item: ItemBase, shape: Array) -> void:
	for row in range(shape.size()):
		for column in range(shape[row].size()):
			if shape[row][column] == 1:
				var cell := item.grid_position + Vector2i(column, row)
				if occupancy_grid[cell.y][cell.x] == item:
					occupancy_grid[cell.y][cell.x] = null