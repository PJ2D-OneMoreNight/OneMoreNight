@tool
class_name Map extends TileMapLayer

# Should move this somewhere else
const CELL_SIZE: float = 32.0

var occupancy: Dictionary[Vector2i, Item] = {} ## Maps map coordinates with items (for simpler collision)
var placed_items: Array[Item] = [] ## All the items currently placed

@export var hide_on_start: bool = true ## Hides the grid when the level starts
@export var show_atlas: bool = false ## Debugging: Disable this to show the body at runtime
var outline_color: Color = Color(0.79417425, 0.6080301, 0.50956357, 0.65800005)
var bad_outline_color: Color = Color("ff000099")
var outline_visible: bool = false

var _grid_mask_texture: ImageTexture ## Kept alive so the shader's texture RID stays valid

func _ready() -> void:
	changed.connect(_update_grid_mask)
	set_notify_transform(true)

	# This is a @tool script: everything below is gameplay setup only.
	if Engine.is_editor_hint():
		return

	hide_outline()
	if show_atlas:
		show_body()
	else:
		hide_body()
	_place_starting_player()
	for child in get_children():
		if child is Item:
			child.hide_placement_outline()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			# All maps share one material, so re-send this map's grid data when
			# it (re)enters the tree, e.g. when switching scene tabs in the editor.
			_refresh_grid()
		NOTIFICATION_TRANSFORM_CHANGED:
			_update_grid_transform()

func _refresh_grid() -> void:
	_update_grid_mask()
	_update_grid_transform()

## Sets a grid shader parameter straight on the RenderingServer, so it is never
## stored in the ShaderMaterial resource (nothing gets saved into map.tscn and
## scenes are not marked as modified in the editor).
func _set_grid_param(param: StringName, value: Variant) -> void:
	if material == null:
		return
	RenderingServer.material_set_param(material.get_rid(), param, value)

## Sends the grid shader one pixel per cell saying whether it has a grid
## (0 = none, 0.5 = good, 1 = bad), so tiles can tell which edges they share.
## Atlas columns are split in thirds like in map_grid.gdshader.
func _update_grid_mask() -> void:
	if tile_set == null:
		_set_grid_param("has_mask", false)
		return
	var rect := get_used_rect()
	if rect.size.x <= 0 or rect.size.y <= 0:
		_set_grid_param("has_mask", false)
		return

	var image := Image.create_empty(rect.size.x, rect.size.y, false, Image.FORMAT_R8)
	for cell in get_used_cells():
		var source := tile_set.get_source(get_cell_source_id(cell)) as TileSetAtlasSource
		if source == null or source.texture == null:
			continue
		var columns := float(source.texture.get_width()) / source.texture_region_size.x
		var column := get_cell_atlas_coords(cell).x
		var value := 0.0
		if column < columns / 3.0:
			value = 0.5
		elif column < columns * 2.0 / 3.0:
			value = 1.0
		image.set_pixelv(cell - rect.position, Color(value, 0.0, 0.0))

	_grid_mask_texture = ImageTexture.create_from_image(image)
	_set_grid_param("cell_mask", _grid_mask_texture.get_rid())
	_set_grid_param("mask_origin", rect.position)
	_set_grid_param("has_mask", true)

## Lets the grid shader convert global positions into cell coordinates.
func _update_grid_transform() -> void:
	var inv := global_transform.affine_inverse()
	_set_grid_param("map_inv_x", inv.x)
	_set_grid_param("map_inv_y", inv.y)
	_set_grid_param("map_inv_origin", inv.origin)

func _place_starting_player() -> void:
	var starting_player: Player = null
	for child in get_children():
		if child is Player:
			if starting_player != null:
				push_error("Map: only one starting player is allowed.")
				child.queue_free()
				continue
			starting_player = child

	if starting_player == null:
		push_error("Map: no starting player is present in the map scene.")
		return

	starting_player.deactivate()
	starting_player.set_placement_state(Item.PlacementState.PLACEABLE)
	var placement := _find_starting_player_placement(starting_player)
	if placement.is_empty():
		push_error("Map: could not find a valid starting position for the player.")
		return
	if not place_item(starting_player, placement["cell"], placement["rotation"]):
		push_error("Map: could not place the starting player.")

func _find_starting_player_placement(player: Player) -> Dictionary:
	var used_rect := get_used_rect()
	var player_size := Vector2i(player.grid_shape[0].size(), player.grid_shape.size())
	var last_origin := used_rect.end - player_size
	if last_origin.x < used_rect.position.x or last_origin.y < used_rect.position.y:
		return {}

	var centering_offset := used_rect.size - player_size
	var ideal_origin := used_rect.position + Vector2i(
		floori(float(centering_offset.x) / 2.0),
		floori(float(centering_offset.y) / 2.0)
	)
	var best_cell := Vector2i.ZERO
	var best_distance := INF
	for y in range(used_rect.position.y, last_origin.y + 1):
		for x in range(used_rect.position.x, last_origin.x + 1):
			var candidate := Vector2i(x, y)
			if not can_place_item(player, candidate, player.rotated):
				continue
			var distance := candidate.distance_squared_to(ideal_origin)
			if distance < best_distance:
				best_cell = candidate
				best_distance = distance

	if best_distance == INF:
		return {}
	return {"cell": best_cell, "rotation": player.rotated}

func hide_outline():
	outline_visible = false
	var c: Color = outline_color
	c.a = 0
	material.set_shader_parameter("line_color", c)
	
	c = bad_outline_color
	c.a = 0
	material.set_shader_parameter("bad_line_color", c)
	material.set_shader_parameter("bad_fill_color", c)

func show_outline():
	if outline_visible:
		return
	outline_visible = true
	material.set_shader_parameter("line_color", outline_color)
	material.set_shader_parameter("bad_line_color", bad_outline_color)
	material.set_shader_parameter("bad_fill_color", bad_outline_color)

## Hides ONLY the map body
func hide_body():
	material.set_shader_parameter("show_tile_art", false)
	#self_modulate.a = 0

## Shows ONLY the map body
func show_body():
	material.set_shader_parameter("show_tile_art", true)
	#self_modulate.a = 1

func get_tile_at(cell: Vector2i) -> MapTile:
	return MapTile.get_tile(get_cell_atlas_coords(cell))

func is_cell_playable(cell: Vector2i) -> bool:
	return get_tile_at(cell).playable

func is_cell_wall(cell: Vector2i) -> bool:
	return get_tile_at(cell).wall

## Returns the cell coordinates on the (global) [param world_position].
func world_to_cell(world_position: Vector2) -> Vector2i:
	var local_pos := to_local(world_position)
	return Vector2i(floori(local_pos.x / CELL_SIZE), floori(local_pos.y / CELL_SIZE))

## Converts cell coordinates into a position for an item.
func cell_to_local_pos(cell: Vector2i) -> Vector2:
	return Vector2(cell) * CELL_SIZE

## Returns [code]true[/code] when [param world_position] is inside the map (on a playable cell).
func is_point_inside(world_position: Vector2) -> bool:
	var cell := world_to_cell(world_position)
	return is_cell_playable(cell)

func is_item_fully_outside_playable_area(origin: Vector2i, shape: Array) -> bool:
	for row in range(shape.size()):
		for column in range(shape[row].size()):
			if shape[row][column] == 1 and is_cell_playable(
				origin + Vector2i(column, row)
			):
				return false
	return true

## Returns [code]true[/code] if [param item] can be placed on the map.
## [param origin], [param item_rotation] and [param shape] are overrides for item properties.
func can_place_item(
	item: Item,
	origin: Vector2i = item.grid_position,
	item_rotation: int = item.rotated,
	shape: Array = item.grid_shape,
) -> bool:
	if not item.can_be_placed:
		return false

	var allows_background := (
		(item.allowed_surfaces & Item.PlacementSurface.BACKGROUND) != 0
	)
	for row in range(shape.size()):
		for column in range(shape[row].size()):
			if shape[row][column] == 0:
				continue
			
			var cell := origin + Vector2i(column, row)
			var tile := get_tile_at(cell)
			if not tile.playable:
				return false
			if tile.wall and _shape_crosses_wall(row, column, shape, tile.rotations):
				return false

			if allows_background and (tile.placement_surfaces & item.allowed_surfaces) == 0:
				return false
			
			var occupying_item: Item = occupancy.get(cell, null)
			if is_instance_valid(occupying_item) and item != occupying_item: # This assumes the item itself should not be counted
				return false

	return allows_background or _has_valid_surface_contact(
		item, origin, shape, item_rotation
	)

func _shape_crosses_wall(
	row: int,
	column: int,
	shape: Array,
	wall_edges: Array[int]
) -> bool:
	for edge_orientation in wall_edges:
		var neighbor := Vector2i(column, row)
		match posmod(edge_orientation, 360):
			0:
				neighbor.y += 1
			90:
				neighbor.x -= 1
			180:
				neighbor.y -= 1
			270:
				neighbor.x += 1
			_:
				continue

		if (
			neighbor.y >= 0
			and neighbor.y < shape.size()
			and neighbor.x >= 0
			and neighbor.x < shape[neighbor.y].size()
			and shape[neighbor.y][neighbor.x] == 1
		):
			return true

	return false

func _has_valid_surface_contact(
	item: Item,
	origin: Vector2i,
	shape: Array,
	item_rotation: int
) -> bool:
	var contact_directions: Array = [
		[0, Item.PlacementSurface.FLOOR],
		[90, Item.PlacementSurface.WALLS],
		[180, Item.PlacementSurface.CEILING],
		[270, Item.PlacementSurface.WALLS],
	]
	for direction in contact_directions:
		var edge_orientation: int = direction[0]
		var surface: int = direction[1]
		if item.can_rotate and edge_orientation != item_rotation:
			continue
		if (item.allowed_surfaces & surface) == 0:
			continue

		var contact_found := false
		var valid_contact := true
		for row in range(shape.size()):
			for column in range(shape[row].size()):
				if shape[row][column] == 0 or not _is_surface_contact_cell(
					row, column, shape, edge_orientation
				):
					continue

				contact_found = true
				var cell := origin + Vector2i(column, row)
				var tile := get_tile_at(cell)
				if (
					(tile.placement_surfaces & surface) == 0
					or not tile.rotations.has(edge_orientation)
				):
					valid_contact = false
					break
			if not valid_contact:
				break

		if contact_found and valid_contact:
			return true

	return false

func _is_surface_contact_cell(
	row: int,
	column: int,
	shape: Array,
	edge_orientation: int
) -> bool:
	match posmod(edge_orientation, 360):
		0:
			return row == shape.size() - 1
		90:
			return column == 0
		180:
			return row == 0
		270:
			return column == shape[0].size() - 1
	return false

func find_placement_at(item: Item, target_origin: Vector2) -> Dictionary:
	var target_cell := Vector2i(roundi(target_origin.x), roundi(target_origin.y))
	var rotations_to_test: Array[int] = []
	var surface_flags := item.allowed_surfaces & (
		Item.PlacementSurface.CEILING
		| Item.PlacementSurface.WALLS
		| Item.PlacementSurface.FLOOR
	)
	if item.can_rotate and surface_flags != 0:
		for step in range(4):
			rotations_to_test.append(posmod(item.rotated + step * 90, 360))
	else:
		rotations_to_test.append(item.rotated)

	for candidate_rotation in rotations_to_test:
		var candidate_shape: Array = item.get_grid_shape_for_rotation(candidate_rotation)
		if can_place_item(item, target_cell, candidate_rotation, candidate_shape):
			return {"cell": target_cell, "rotation": candidate_rotation}

	return {}

func find_next_valid_rotation(item: Item) -> int:
	for step in range(1, 5):
		var candidate_rotation: int = posmod(item.rotated + step * 90, 360)
		var candidate_shape: Array = item.get_grid_shape_for_rotation(candidate_rotation)
		if can_place_item(item, item.grid_position, candidate_rotation, candidate_shape):
			return candidate_rotation

	return item.rotated

func place_item(item: Item, cell: Vector2i, target_rotation: int) -> bool:
	if item is Player:
		for child in get_children():
			if child is Player and child != item and not child.is_queued_for_deletion():
				push_error("Map: cannot place more than one player.")
				return false

	var shape: Array = item.get_grid_shape_for_rotation(target_rotation)
	if not can_place_item(item, cell, target_rotation, shape):
		return false

	item.set_orientation(target_rotation, CELL_SIZE)
	item.grid_position = cell
	item.position = cell_to_local_pos(cell)
	item.z_index = 0
	item.modulate = Color.WHITE

	if item.get_parent() != self:
		if item.get_parent() != null:
			item.get_parent().remove_child(item)
		add_child(item)
	
	occupy_item(item)
	if not placed_items.has(item):
		placed_items.append(item)
	var cb := _on_placed_item_tree_exiting.bind(item)
	if not item.tree_exiting.is_connected(cb):
		item.tree_exiting.connect(cb, CONNECT_ONE_SHOT)
	item.placed.emit()
	return true

func _on_placed_item_tree_exiting(item: Item) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	unregister_item(item)

func occupy_item(item: Item) -> void:
	for row in range(item.grid_shape.size()):
		for col in range(item.grid_shape[row].size()):
			if item.grid_shape[row][col] == 1:
				var cell := item.grid_position + Vector2i(col, row)
				occupancy[cell] = item

func release_item(item: Item) -> void:
	if not is_instance_valid(item):
		for cell in occupancy.keys():
			if not is_instance_valid(occupancy[cell]):
				occupancy.erase(cell)
		return
	for row in range(item.grid_shape.size()):
		for col in range(item.grid_shape[row].size()):
			if item.grid_shape[row][col] == 1:
				var cell := item.grid_position + Vector2i(col, row)
				if occupancy.get(cell) == item:
					occupancy.erase(cell)
	item.released.emit()

func unregister_item(item: Item) -> void:
	if not is_instance_valid(item):
		placed_items = placed_items.filter(func(it): return is_instance_valid(it))
		return
	var cb := _on_placed_item_tree_exiting.bind(item)
	if item.tree_exiting.is_connected(cb):
		item.tree_exiting.disconnect(cb)
	release_item(item)
	placed_items.erase(item)

func remove_item(item: Item) -> void:
	if not is_instance_valid(item):
		return
	unregister_item(item)
	item.queue_free()

func clear_placed_items() -> void:
	var items := placed_items.duplicate()
	for item in items:
		if is_instance_valid(item) and item is Player:
			continue
		remove_item(item)

func get_item_at(world_position: Vector2) -> Item:
	var cell := world_to_cell(world_position)
	return get_item_at_cell(cell)

func get_item_at_cell(cell: Vector2i) -> Item:
	var item: Item = occupancy.get(cell, null)
	if is_instance_valid(item):
		return item
	return null
